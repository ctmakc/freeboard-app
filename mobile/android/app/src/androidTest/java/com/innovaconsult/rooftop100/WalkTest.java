package com.innovaconsult.rooftop100;

import static org.junit.Assert.assertTrue;

import android.os.SystemClock;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;
import androidx.test.uiautomator.By;
import androidx.test.uiautomator.UiDevice;
import androidx.test.uiautomator.UiObject2;
import androidx.test.uiautomator.Until;
import java.io.File;
import java.io.FileWriter;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.Test;
import org.junit.runner.RunWith;

/** Запуск, партия до 3-го дня касаниями, убить приложение, открыть снова: партия с того же дня. */
@RunWith(AndroidJUnit4.class)
public class WalkTest {
    static final String APP = "com.innovaconsult.rooftop100";
    final UiDevice device = UiDevice.getInstance(InstrumentationRegistry.getInstrumentation());
    final File dir = InstrumentationRegistry.getInstrumentation().getContext().getExternalFilesDir("walk");

    void shot(String name) { device.takeScreenshot(new File(dir, name + ".png")); }

    void launch() throws Exception {
        device.executeShellCommand("am start -W -n " + APP + "/.MainActivity");
        assertTrue(device.wait(Until.hasObject(By.pkg(APP)), 20000));
    }

    UiObject2 find(String regex, long wait) {
        return device.wait(Until.findObject(By.text(Pattern.compile(regex, Pattern.DOTALL))), wait);
    }

    int day() {
        int best = 0;
        Pattern p = Pattern.compile("(?:Day|День) (\\d+)");
        for (UiObject2 o : device.findObjects(By.text(p))) {
            try {
                Matcher m = p.matcher(o.getText());
                if (m.matches()) best = Math.max(best, Integer.parseInt(m.group(1)));
            } catch (RuntimeException stale) { /* экран перерисовался */ }
        }
        return best;
    }

    @Test
    public void walk() throws Exception {
        device.executeShellCommand("am force-stop " + APP);
        launch();
        UiObject2 start = find("(Start day 1|Начать день 1).*", 60000);
        if (start == null) { shot("fail-title"); device.dumpWindowHierarchy(new File(dir, "fail.xml")); }
        assertTrue("title screen", start != null);
        SystemClock.sleep(2000);
        shot("01-title");
        start.click();
        SystemClock.sleep(2000);
        shot("02-jobs");

        long end = SystemClock.uptimeMillis() + 150000;
        while (day() < 3 && SystemClock.uptimeMillis() < end) {
            UiObject2 go = find("(Start|Resume|Начать|Продолжить)(,? .*)?|Continue|Дальше", 500);
            if (go != null) try { go.click(); } catch (RuntimeException stale) { /* перерисовка */ }
            SystemClock.sleep(500);
        }
        int before = day();
        if (before < 3) { shot("fail-day"); device.dumpWindowHierarchy(new File(dir, "fail.xml")); }
        assertTrue("day 3 reached, got " + before, before >= 3);
        shot("03-day3");

        // «Назад»: в партии закрывать нечего — приложение сворачивается и не закрывается
        device.pressBack();
        SystemClock.sleep(2500);
        shot("04-after-back");
        boolean minimized = !APP.equals(device.getCurrentPackageName());
        launch();
        SystemClock.sleep(2000);
        before = day();

        device.pressHome();
        SystemClock.sleep(3000);
        String audio = device.executeShellCommand("dumpsys audio");
        StringBuilder players = new StringBuilder();
        for (String l : audio.split("\n")) if (l.contains("AudioPlaybackConfiguration")) players.append(l.trim()).append('\n');

        device.executeShellCommand("am force-stop " + APP);
        SystemClock.sleep(2000);
        launch();
        UiObject2 resume = find("(Continue, day|Продолжить, день) \\d+.*", 60000);
        assertTrue("run restored", resume != null);
        SystemClock.sleep(2000);
        shot("05-reopened");
        Matcher m = Pattern.compile("\\d+").matcher(resume.getText());
        assertTrue(m.find());
        int saved = Integer.parseInt(m.group());
        try (FileWriter w = new FileWriter(new File(dir, "result.txt"))) {
            w.write("day before kill: " + before + "\nday after reopen: " + saved + "\nback minimized: " + minimized
                + "\nplayers while in background:\n" + players);
        }
        assertTrue("same day, " + before + " -> " + saved, saved >= before && saved <= before + 2);
        resume.click();
        SystemClock.sleep(3000);
        shot("06-continued");
        assertTrue("back button minimizes", minimized);
    }
}
