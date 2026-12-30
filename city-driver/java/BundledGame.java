package fun.boardtable.citydriver;

import android.app.Activity;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;

/** Unpacks the game file that build.sh put inside the APK, once. */
public final class BundledGame {
    private static final String FOLDER = "gamedata";

    public interface Progress { void show(boolean busy, String message); }

    public static void unpack(Activity screen, File folder, Progress progress) {
        String[] names;
        try {
            names = screen.getAssets().list(FOLDER);
        } catch (IOException e) {
            return;
        }
        boolean complete = true;
        for (String name : names) complete &= new File(folder, name).isFile();
        if (complete) return;
        progress.show(true, "Unpacking the game file. This happens once…");
        new Thread(() -> {
            String result = "Game file unpacked. Ready to play.";
            try {
                folder.mkdirs();
                for (String name : names) unpackOne(screen, folder, name);
            } catch (IOException e) {
                result = "Unpacking failed: " + e;
            }
            String message = result;
            screen.runOnUiThread(() -> progress.show(false, message));
        }, "Bundled game").start();
    }

    private static void unpackOne(Activity screen, File folder, String name) throws IOException {
        File part = new File(folder, name + ".part");
        try (InputStream in = screen.getAssets().open(FOLDER + "/" + name)) {
            Files.copy(in, part.toPath(), StandardCopyOption.REPLACE_EXISTING);
        }
        if (!part.renameTo(new File(folder, name))) throw new IOException("Could not unpack " + name);
    }
}
