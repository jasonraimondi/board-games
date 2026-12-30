package fun.boardtable.citydriver;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.Application;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.Process;
import java.util.HashMap;
import java.util.Map;

/** Gives each of the engine's screens a Board menu, and holds what edit-engine.py calls from them. */
public final class BoardApp extends Application implements Application.ActivityLifecycleCallbacks {
    /** Board draws its settings button over the top-right corner, up to 96 px from both edges. */
    public static final int BUTTON_WIDTH = 112;
    private static final int BUTTON_CORNER = 104;
    private static final int ENGINE_STOP_MS = 3000;
    private static final Map<Activity, BoardMenu> menus = new HashMap<>();

    @Override public void onCreate() {
        super.onCreate();
        registerActivityLifecycleCallbacks(this);
    }

    public static void beforeQuit(Activity screen, Runnable action) { menus.get(screen).beforeQuit(action); }

    public static void quit(Activity screen) { menus.get(screen).quit(); }

    public static boolean quitting(Activity screen) {
        BoardMenu menu = menus.get(screen);
        return menu != null && menu.quitting();
    }

    /** The engine keeps state in static memory, such as open sound files, so every game needs a new process. */
    public static void endProcess(Thread game) {
        new Handler(Looper.getMainLooper()).post(() -> {
            try {
                if (game != null) game.join(ENGINE_STOP_MS);
            } catch (InterruptedException ignored) {
            }
            Process.killProcess(Process.myPid());
        });
    }

    /** Control sizes follow the screen height, not its density: 68 x 46 units are about 30 x 20 mm on Board. */
    public static int unit(int screenHeight, float units) { return Math.round(units * screenHeight / 675f); }

    /** The top of a control, moved down when it would lie under the settings button. */
    public static int clearTop(int right, int top, int screenWidth) {
        return right > screenWidth - BUTTON_CORNER ? Math.max(top, BUTTON_CORNER) : top;
    }

    public static String noFilePicker(Activity screen) {
        String message = "This device has no file picker. The game file must be put inside the APK when it is built, with build.sh.";
        new AlertDialog.Builder(screen).setTitle("No file picker").setMessage(message).setPositiveButton("OK", null).show();
        return message;
    }

    @Override public void onActivityCreated(Activity screen, Bundle state) { menus.put(screen, new BoardMenu(screen)); }
    @Override public void onActivityStarted(Activity screen) {}
    @Override public void onActivityResumed(Activity screen) { menus.get(screen).resume(); }
    @Override public void onActivityPaused(Activity screen) { menus.get(screen).pause(); }
    @Override public void onActivityStopped(Activity screen) {}
    @Override public void onActivitySaveInstanceState(Activity screen, Bundle state) {}
    @Override public void onActivityDestroyed(Activity screen) { menus.remove(screen).destroy(); }
}
