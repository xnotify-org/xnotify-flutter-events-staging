package ai.xnotify.flutter.events

import android.app.Activity
import android.app.ActivityManager
import android.app.Application
import android.os.Looper
import android.os.Process
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.test.core.app.ApplicationProvider
import androidx.work.Configuration
import androidx.work.WorkManager
import com.xnotify.eventtracker.EventTracker
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import java.lang.reflect.Proxy
import java.time.Duration
import java.util.Collections
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.After
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.util.ReflectionHelpers

/** Like Flutter's own activity, it has a lifecycle to ask. */
class FlutterScreen : Activity(), LifecycleOwner {
  override val lifecycle = LifecycleRegistry(this)

  override fun onStart() {
    super.onStart()
    lifecycle.currentState = Lifecycle.State.STARTED
  }

  override fun onResume() {
    super.onResume()
    lifecycle.currentState = Lifecycle.State.RESUMED
  }

  override fun onStop() {
    super.onStop()
    lifecycle.currentState = Lifecycle.State.CREATED
  }
}

class NativeInbox : Activity()

/** Runs the bridge against the real native SDK, without a network. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class XNotifyEventsPluginTest {
  private val application: Application = ApplicationProvider.getApplicationContext()
  private val plugin = XNotifyEventsPlugin()
  private val log = Collections.synchronizedList(mutableListOf<String>())

  @Before
  fun setUp() {
    // The SDK keeps one tracker per process, and the tests share a process.
    ReflectionHelpers.setStaticField(EventTracker::class.java, "instance", null)
    if (!WorkManager.isInitialized()) {
      WorkManager.initialize(application, Configuration.Builder().build())
    }
    val process = ActivityManager.RunningAppProcessInfo("app", Process.myPid(), null)
    process.importance = ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND
    shadowOf(application.getSystemService(ActivityManager::class.java)).setProcesses(listOf(process))
    EventTracker.setLogger { _, line -> log += line }

    val type = FlutterPlugin.FlutterPluginBinding::class.java
    val constructor = type.constructors.single()
    val arguments =
      constructor.parameterTypes.map {
        when (it) {
          android.content.Context::class.java -> application
          BinaryMessenger::class.java -> ReflectionHelpers.createNullProxy(it)
          else -> null
        }
      }
    plugin.onAttachedToEngine(
      constructor.newInstance(*arguments.toTypedArray()) as FlutterPlugin.FlutterPluginBinding
    )
  }

  private fun initialize(screenView: Boolean = false) =
    plugin.initialize(
      "test-key",
      OptionsMessage(
        debug = true,
        appOpen = true,
        screenView = screenView,
        appMinimized = true,
        userIdle = true,
        appExit = true,
        sessionStart = true,
        sessionExpired = true,
        firstOpen = true,
        deepLinkOpened = true,
        userEngagement = true,
        formStart = true,
        formSubmit = true,
        searchResults = true,
        appUpdated = true,
        idleTimeoutSeconds = 30,
        exitIntentTimeoutSeconds = 15,
        engagementHeartbeatSeconds = 0,
      ),
    )

  private fun openFlutterScreen() =
    Robolectric.buildActivity(FlutterScreen::class.java).setup().also { screen ->
      val binding =
        Proxy.newProxyInstance(
          javaClass.classLoader,
          arrayOf(ActivityPluginBinding::class.java),
        ) { _, method, _ ->
          if (method.name == "getActivity") screen.get() else null
        }
      plugin.onAttachedToActivity(binding as ActivityPluginBinding)
    }

  /** The SDK works on its own thread: waits until it has logged nothing for a while. */
  private fun waitUntilQuiet() {
    val end = System.currentTimeMillis() + 30_000
    var lines = -1
    while (lines != log.size && System.currentTimeMillis() < end) {
      lines = log.size
      Thread.sleep(1500)
    }
  }

  // Otherwise late events of this test would show up in the next one.
  @After fun tearDown() = waitUntilQuiet()

  /** The events the SDK has queued so far, in order. */
  private fun queued(): List<String> {
    shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1))
    waitUntilQuiet()
    return log.filter { "Queued: " in it }.map { it.substringAfter("Queued: ").trim() }
  }

  private fun nativeScreenName(): String? {
    val engine =
      ReflectionHelpers.getField<Any>(EventTracker.getInstance(), "autoEventEngine")
    return ReflectionHelpers.callInstanceMethod(engine, "screenName")
  }

  @Test
  fun `a screen name is recorded once, and survives the inbox`() {
    val screen = openFlutterScreen()
    initialize()
    plugin.setScreenName("cart")

    screen.pause()
    val inbox = Robolectric.buildActivity(NativeInbox::class.java).setup()
    assertEquals("NativeInbox", nativeScreenName())
    inbox.pause().stop()
    screen.resume()

    assertEquals("cart", nativeScreenName())
    assertEquals(1, queued().count { it == "screen_view" })
  }

  @Test
  fun `with native screen views on, a name is not recorded twice`() {
    openFlutterScreen()
    initialize(screenView = true)
    assertEquals(1, queued().count { it == "screen_view" }) // the native screen itself
    plugin.setScreenName("cart")
    assertEquals(2, queued().count { it == "screen_view" })
  }

  @Test
  fun `events are queued after a start from Dart`() {
    val screen = openFlutterScreen()
    initialize()
    plugin.track("buy", mapOf("price" to 9.5, "coupon" to null))
    plugin.trackSearch("shoes")
    plugin.trackFormSubmit(3, 1)
    screen.pause().stop()
    val events = queued()
    assertTrue("$events", events.containsAll(listOf("buy", "view_search_results", "form_submit")))
  }

  @Test
  fun `a start from Dart records the whole launch`() {
    val screen = openFlutterScreen()
    initialize()
    assertEquals(listOf("first_open", "session_start", "app_open"), queued())

    screen.pause().stop()
    val events = queued()
    assertTrue("$events", events.containsAll(listOf("user_engagement", "app_minimized")))
  }

  @Test
  fun `opening and closing the inbox is not leaving the app`() {
    val screen = openFlutterScreen()
    initialize()

    screen.pause()
    val inbox = Robolectric.buildActivity(NativeInbox::class.java).setup()
    screen.stop()
    queued()
    inbox.pause()
    screen.restart().start().resume()
    inbox.stop()

    val events = queued()
    assertEquals("$events", 1, events.count { it == "app_open" })
    assertEquals("$events", 0, events.count { it == "app_minimized" })
  }

  @Test
  fun `deleting reports its result on the main thread`() {
    initialize()
    var answer: Pair<Boolean, Boolean>? = null
    plugin.deleteLocalData {
      answer = it.getOrThrow() to (Looper.myLooper() == Looper.getMainLooper())
    }
    val end = System.currentTimeMillis() + 30_000
    while (answer == null && System.currentTimeMillis() < end) {
      Thread.sleep(50)
      shadowOf(Looper.getMainLooper()).idle()
    }
    assertEquals(true to true, answer)
  }

  @Test
  fun `a Push plugin from another environment is refused`() {
    val info = shadowOf(application.packageManager).getInternalMutablePackageInfo(application.packageName)
    val metaData = info.applicationInfo!!.metaData
    val events = metaData.getString("ai.xnotify.flutter.events.environment")!!

    metaData.putString("ai.xnotify.flutter.push.environment", events)
    initialize()

    metaData.putString("ai.xnotify.flutter.push.environment", "other")
    val error = assertThrows(FlutterError::class.java) { initialize() }
    assertEquals("environment_mismatch", error.code)
    assertTrue(error.message!!, events in error.message!! && "other" in error.message!!)
  }
}
