package com.game.sdk;

import android.app.Application;

import androidx.multidex.MultiDex;

import com.mxz.westwu.AgXjlSDK;

public class ChampApplication extends Application {
    @Override
    public void onCreate() {
        super.onCreate();
        AgXjlSDK.initApplication(this);
        MultiDex.install(this);
    }
}
