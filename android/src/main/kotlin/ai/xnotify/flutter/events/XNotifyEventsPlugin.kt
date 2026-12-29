package ai.xnotify.flutter.events

import android.app.Activity
import android.app.Application
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import com.xnotify.eventtracker.AutoEventConfig
import com.xnotify.eventtracker.EventTracker
import com.xnotify.eventtracker.EventTrackerOptions
import com.xnotify.eventtracker.EventTracking
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

class XNotifyEventsPlugin :
  FlutterPlugin, ActivityAware, EventsHostApi, Application.ActivityLifecycleCallbacks {
  private lateinit var application: Application
  private var flutterActivity: Activity? = null
  private var screenName: String? = null
  private var watchingActivities = false
  private val tracker: EventTracking
    get() = EventTracker.getInstance()

  private companion object {
    /** Whether the SDK records native screens itself. Set once, as the SDK's options are. */
    var nativeScreenViews = false
  }

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    application = binding.applicationContext as Application
    EventsHostApi.setUp(binding.binaryMessenger, this)
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    EventsHostApi.setUp(binding.binaryMessenger, null)
    application.unregisterActivityLifecycleCallbacks(this)
    watchingActivities = false
  }

  override fun initialize(eventKey: String, options: OptionsMessage) {
    checkEnvironments()
    val isFirst = !EventTracker.isInitialized
    if (isFirst) nativeScreenViews = options.screenView
    EventTracker.initialize(
      application,
      eventKey,
      EventTrackerOptions(
        debug = options.debug,
        autoEvents =
          AutoEventConfig(
            appOpen = options.appOpen,
            screenView = options.screenView,
            appMinimized = options.appMinimized,
            userIdle = options.userIdle,
            appExit = options.appExit,
            sessionExpired = options.sessionExpired,
            sessionStart = options.sessionStart,
            firstOpen = options.firstOpen,
            deepLinkOpened = options.deepLinkOpened,
            userEngagement = options.userEngagement,
            formStart = options.formStart,
            formSubmit = options.formSubmit,
            viewSearchResults = options.searchResults,
            appUpdated = options.appUpdated,
            engagementHeartbeatSeconds = options.engagementHeartbeatSeconds.toInt(),
            idleTimeoutSeconds = options.idleTimeoutSeconds.toInt(),
            exitIntentTimeoutSeconds = options.exitIntentTimeoutSeconds.toInt(),
          ),
      ),
    )
    if (isFirst) reportOpenScreen()
    // After the SDK has registered its own callbacks, so that ours run second.
    if (!watchingActivities) {
      application.registerActivityLifecycleCallbacks(this)
      watchingActivities = true
    }
  }

  /**
   * The SDK counts the screens that open and close, to know when the user leaves the app. Dart
   * starts it when Flutter's screen is already open, so the count would be one too low: `app_open`
   * would be missing, and closing the inbox would look like leaving the app. The SDK has no method
   * for this, so tell its watcher directly. The consumer rules keep the names used here.
   */
  private fun reportOpenScreen() {
    val activity = flutterActivity ?: return
    val state = (activity as? LifecycleOwner)?.lifecycle?.currentState ?: return
    val type = Class.forName("com.xnotify.eventtracker.internal.lifecycle.AppLifecycleWatcher")
    val watcher =
      type.getDeclaredField("installed").apply { isAccessible = true }.get(null)
        as Application.ActivityLifecycleCallbacks
    if (state.isAtLeast(Lifecycle.State.STARTED)) watcher.onActivityStarted(activity)
    if (state.isAtLeast(Lifecycle.State.RESUMED)) watcher.onActivityResumed(activity)
  }

  /** An app must not mix, for example, staging Events with global Push. */
  private fun checkEnvironments() {
    val metaData =
      application.packageManager
        .getApplicationInfo(application.packageName, PackageManager.GET_META_DATA)
        .metaData
    val events = metaData?.getString("ai.xnotify.flutter.events.environment")
    val push = metaData?.getString("ai.xnotify.flutter.push.environment") ?: return
    if (events != push) {
      throw FlutterError(
        "environment_mismatch",
        "xnotify_events is for $events, but xnotify_push is for $push. Install both from the " +
          "same environment.",
      )
    }
  }

  override fun track(name: String, properties: Map<String, Any?>) = tracker.track(name, properties)

  override fun page(name: String, properties: Map<String, Any?>) = tracker.page(name, properties)

  override fun setScreenName(name: String) {
    screenName = name
    tracker.setScreenName(name)
    // With its own screen events off, the SDK only remembers the name.
    if (!nativeScreenViews) tracker.track("screen_view", mapOf("screen_name" to name))
  }

  override fun trackSearch(term: String) = tracker.trackSearch(term)

  override fun trackFormSubmit(fieldCount: Long, secureFieldCount: Long) =
    tracker.trackFormSubmit(fieldCount.toInt(), secureFieldCount.toInt())

  override fun identify(
    externalId: String?,
    phone: String?,
    email: String?,
    traits: Map<String, Any?>,
  ) = tracker.identify(externalId, phone, email, traits)

  override fun reset() = tracker.reset()

  override fun flush() = tracker.flush()

  override fun handleDeepLink(url: String) = tracker.handleDeepLink(url)

  override fun getCampaignId(): String? = tracker.getCampaignId()

  override fun clearCampaignId() = tracker.clearCampaignId()

  override fun setTrackingEnabled(enabled: Boolean) = tracker.setTrackingEnabled(enabled)

  override fun deleteLocalData(callback: (Result<Boolean>) -> Unit) {
    // The SDK answers on its own thread, and Flutter accepts answers on the main one only.
    val main = Handler(Looper.getMainLooper())
    tracker.deleteLocalDataWithResult { deleted -> main.post { callback(Result.success(deleted)) } }
  }

  /**
   * The SDK renames the screen after the native one whenever that resumes, for example when the
   * inbox closes. Set Flutter's name again.
   */
  override fun onActivityResumed(activity: Activity) {
    if (activity === flutterActivity) screenName?.let(tracker::setScreenName)
  }

  override fun onAttachedToActivity(binding: ActivityPluginBinding) {
    flutterActivity = binding.activity
  }

  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
    onAttachedToActivity(binding)

  override fun onDetachedFromActivity() {
    flutterActivity = null
  }

  override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

  override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) = Unit

  override fun onActivityStarted(activity: Activity) = Unit

  override fun onActivityPaused(activity: Activity) = Unit

  override fun onActivityStopped(activity: Activity) = Unit

  override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit

  override fun onActivityDestroyed(activity: Activity) = Unit
}
