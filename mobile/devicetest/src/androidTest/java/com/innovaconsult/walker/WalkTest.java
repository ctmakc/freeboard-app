package com.innovaconsult.walker;

import static org.junit.Assert.assertTrue;

import android.graphics.Bitmap;
import android.graphics.Color;
import android.graphics.Point;
import android.os.SystemClock;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;
import androidx.test.uiautomator.UiDevice;
import java.io.File;
import java.io.FileWriter;
import org.junit.Test;
import org.junit.runner.RunWith;

/**
 * Запуск, партия касаниями, убить приложение, открыть снова. Релизный WebView не отдаёт кнопки по тексту,
 * поэтому тест ищет на снимке экрана большую зелёную кнопку и жмёт её; день читается по снимкам глазами.
 */
@RunWith(AndroidJUnit4.class)
public class WalkTest {
    static final String APP = "com.innovaconsult.rooftop100";
    final UiDevice device = UiDevice.getInstance(InstrumentationRegistry.getInstrumentation());
    final File dir = InstrumentationRegistry.getInstrumentation().getTargetContext().getExternalFilesDir("walk");
    final StringBuilder log = new StringBuilder();

    void shot(String name) { device.takeScreenshot(new File(dir, name + ".png")); }

    void launch() throws Exception {
        device.executeShellCommand("am start -W -n " + APP + "/.MainActivity");
        SystemClock.sleep(9000);
    }

    /** Центр самой высокой зелёной полосы в нижней половине экрана (кнопка действия). */
    Point green() {
        Bitmap b = InstrumentationRegistry.getInstrumentation().getUiAutomation().takeScreenshot();
        int w = b.getWidth(), h = b.getHeight(), best = 0, bestY = 0, bestX = 0, run = 0;
        long sumX = 0, count = 0;
        for (int y = h / 2; y < h; y += 4) {
            int n = 0;
            long sx = 0;
            for (int x = 0; x < w; x += 6) {
                int c = b.getPixel(x, y), r = Color.red(c), g = Color.green(c), bl = Color.blue(c);
                if (g > 110 && g > r + 40 && g > bl + 50) { n++; sx += x; }
            }
            if (n * 6 > w / 8) {
                run++; sumX += sx; count += n;
                if (run > best) { best = run; bestY = y - run * 2; bestX = (int) (sumX / count); }
            } else { run = 0; sumX = 0; count = 0; }
        }
        b.recycle();
        return best >= 8 ? new Point(bestX, bestY) : null;
    }

    boolean tapGreen(String why) {
        Point p = green();
        if (p == null) return false;
        log.append(why).append(": tap ").append(p.x).append(',').append(p.y).append('\n');
        device.click(p.x, p.y);
        return true;
    }

    @Test
    public void walk() throws Exception {
        try {
            device.executeShellCommand("am force-stop " + APP);
            launch();
            device.dumpWindowHierarchy(new File(dir, "title.xml"));
            shot("01-title");
            assertTrue("title button", tapGreen("start day 1"));
            SystemClock.sleep(2500);
            shot("02-jobs");
            // дни идут по 4,5 с; когда игра останавливается, снова жмём зелёную кнопку
            long end = SystemClock.uptimeMillis() + 24000;
            int i = 0;
            while (SystemClock.uptimeMillis() < end) {
                tapGreen("play");
                SystemClock.sleep(3000);
                shot("03-play-" + (i++));
            }
            // «Назад» в партии: закрывать нечего, приложение сворачивается
            device.pressBack();
            SystemClock.sleep(2500);
            shot("04-after-back");
            log.append("package after back: ").append(device.getCurrentPackageName()).append('\n');
            launch();
            shot("05-before-home");
            device.pressHome();
            SystemClock.sleep(4000);
            for (String l : device.executeShellCommand("dumpsys audio").split("\n"))
                if (l.contains("AudioPlaybackConfiguration")) log.append("background ").append(l.trim()).append('\n');
            log.append("pid before kill: ").append(device.executeShellCommand("pidof " + APP).trim()).append('\n');
            device.executeShellCommand("am force-stop " + APP);
            SystemClock.sleep(2000);
            log.append("pid after kill: '").append(device.executeShellCommand("pidof " + APP).trim()).append("'\n");
            launch();
            shot("06-reopened");
            assertTrue("continue button", tapGreen("continue"));
            SystemClock.sleep(3000);
            shot("07-continued");
            // меню открывается и закрывается кнопкой «Назад»
            device.click((int) (device.getDisplayWidth() * 0.92), (int) (device.getDisplayHeight() * 0.075));
            SystemClock.sleep(1500);
            shot("08-menu");
            device.pressBack();
            SystemClock.sleep(1500);
            shot("09-menu-closed");
            log.append("package after closing menu: ").append(device.getCurrentPackageName()).append('\n');
        } finally {
            try (FileWriter w = new FileWriter(new File(dir, "log.txt"))) { w.write(log.toString()); }
        }
    }
}
