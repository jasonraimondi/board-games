package com.godot.game.app;

import android.app.Activity;
import android.app.Application;
import android.os.Bundle;

/** Replaces the class of the same name in Godot's Android template, to attach Board's menu. */
public class GodotApplication extends Application implements Application.ActivityLifecycleCallbacks {
    private BoardMenu menu;

    @Override public void onCreate() {
        super.onCreate();
        registerActivityLifecycleCallbacks(this);
    }

    @Override public void onActivityCreated(Activity activity, Bundle state) { menu = new BoardMenu(activity); }
    @Override public void onActivityResumed(Activity activity) { menu.resume(); }
    @Override public void onActivityPaused(Activity activity) { menu.pause(); }
    @Override public void onActivityDestroyed(Activity activity) { menu.destroy(); }
    @Override public void onActivityStarted(Activity activity) {}
    @Override public void onActivityStopped(Activity activity) {}
    @Override public void onActivitySaveInstanceState(Activity activity, Bundle state) {}
}
