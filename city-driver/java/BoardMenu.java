package fun.boardtable.citydriver;

import android.app.Activity;
import android.os.Binder;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.util.Log;
import co.harrishill.board.core.ServiceConnector;
import co.harrishill.overlayservice.IPauseResultCallback;
import co.harrishill.overlayservice.ISystemOverlayService;
import java.util.ArrayList;

/**
 * Gives Board's settings button a pause menu with Quit. Without Board's services it does nothing.
 *
 * It talks to the overlay service directly. BoardNativePlugin.initialize() would also start the
 * Piece reader, which this game does not need and which ends the whole process when it fails.
 */
final class BoardMenu {
    private static final String TAG = "BoardMenu", APP_ID = "e8b3a3eb-cd16-4b72-b21f-3b34ac95d904", NAME = "City Driver";
    private static final int SETTLE_MS = 1500, QUIT_MS = 500;
    private final Activity activity;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final IBinder token = new Binder();
    private final Runnable show = this::show;
    private final ServiceConnector services = new ServiceConnector();
    private Runnable beforeQuit = () -> {};
    private boolean resumed, quitting;

    private final IPauseResultCallback.Stub result = new IPauseResultCallback.Stub() {
        @Override public void onResult(Bundle bundle) {
            String action = bundle.getString("actionType");
            if ("EXIT_GAME_UNSAVED".equals(action) || "EXIT_GAME_SAVED".equals(action)) handler.post(BoardMenu.this::quit);
        }
        @Override public void onDismissed() {}
        @Override public void onError(String message) { Log.e(TAG, "Pause menu: " + message); }
    };

    BoardMenu(Activity activity) {
        this.activity = activity;
        services.setServiceReadyCallback(new ServiceConnector.ServiceReadyCallback() {
            @Override public void onServicesReady() { handler.post(show); }
            @Override public void onServiceBindingFailed(String name) { Log.w(TAG, "Not on Board? No " + name); }
        });
        services.initialize(activity);
    }

    void beforeQuit(Runnable action) { beforeQuit = action; }

    void resume() {
        resumed = true;
        services.ensureConnected();
        handler.post(show);
        // The previous activity hides the button when it stops, which can be after this one resumes.
        handler.postDelayed(show, SETTLE_MS);
    }

    void pause() {
        resumed = false;
        handler.removeCallbacks(show);
        ISystemOverlayService overlay = services.getOverlayService();
        if (overlay == null) return;
        try {
            overlay.hideSystemMenuButton(token);
        } catch (Exception e) {
            Log.e(TAG, "Could not hide the settings button", e);
        }
    }

    void destroy() { services.cleanup(); }

    boolean quitting() { return quitting; }

    private void show() {
        ISystemOverlayService overlay = services.getOverlayService();
        if (overlay == null || !resumed || quitting) return;
        Bundle menu = new Bundle();
        menu.putString("gameId", APP_ID);
        menu.putString("gameName", NAME);
        menu.putInt("gameColor", 0);
        menu.putString("fontColorStyle", "LIGHT");
        menu.putBoolean("offerSaveOption", false);
        menu.putParcelableArrayList("customButtons", new ArrayList<Bundle>());
        menu.putParcelableArrayList("audioTracks", new ArrayList<Bundle>());
        try {
            overlay.setPauseContext(menu, result);
            overlay.showSystemMenuButton(token);
        } catch (Exception e) {
            Log.e(TAG, "No pause menu", e);
        }
    }

    void quit() {
        if (quitting) return;
        quitting = true;
        beforeQuit.run();
        handler.postDelayed(() -> {
            ISystemOverlayService overlay = services.getOverlayService();
            try {
                if (overlay != null) overlay.terminateApp();
            } catch (Exception e) {
                Log.e(TAG, "Board did not end the app", e);
            }
            activity.finishAffinity();
        }, QUIT_MS);
    }
}
