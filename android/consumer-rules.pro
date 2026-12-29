# From Android Gradle plugin 9, R8 removes constructors that the native SDK's WorkManager
# 2.9.1 calls by name. Without these rules a release build closes on start.
# The native SDK has them itself from staging 1.2.11, but not in global 1.1.2 and pk 1.0.4.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class * extends androidx.work.InputMerger { <init>(); }

# XNotifyEventsPlugin.reportOpenScreen finds these by name.
-keep class com.xnotify.eventtracker.internal.lifecycle.AppLifecycleWatcher {
    private static com.xnotify.eventtracker.internal.lifecycle.AppLifecycleWatcher installed;
}
