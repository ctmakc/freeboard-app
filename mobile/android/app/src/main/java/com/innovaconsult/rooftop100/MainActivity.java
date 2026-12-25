package com.innovaconsult.rooftop100;

import android.content.pm.ActivityInfo;
import android.content.res.Configuration;
import android.os.Bundle;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        lockPhonePortrait(getResources().getConfiguration());
        super.onCreate(savedInstanceState);
    }

    @Override
    public void onConfigurationChanged(Configuration config) {
        super.onConfigurationChanged(config);
        lockPhonePortrait(config);
    }

    /** Телефон — только вертикаль; планшет и раскрытый складной — любое положение. */
    private void lockPhonePortrait(Configuration config) {
        setRequestedOrientation(config.smallestScreenWidthDp < 600
            ? ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
            : ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);
    }
}
