package com.game.sdk;

import android.app.Activity;
import com.mxz.westwu.ui.activity.GameResPonActivity;

public class StartActivity extends GameResPonActivity {
    @Override
    public Class<? extends Activity> getGameMainActivity() {
        return GameSdkActivity.class;
    }


}
