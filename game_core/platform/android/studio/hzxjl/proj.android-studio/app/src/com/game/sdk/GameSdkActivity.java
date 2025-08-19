package com.game.sdk;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.util.Log;
import android.widget.Toast;

import com.game.core.GameActivity;
import com.game.core.GameHelper;
import com.hjq.permissions.OnPermission;
import com.hjq.permissions.XXPermissions;
import com.mxz.westwu.AgXjlSDK;
import com.mxz.westwu.listener.MountainSdkLoginListener;
import com.mxz.westwu.listener.SdkInitListener;

import java.util.List;

public class GameSdkActivity extends GameActivity {

    public static String TAG = "GameSdkActivity";
    public static Boolean IS_DEBUG = true;
    private Activity activity = this;
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        activity = this;
        super.onCreate(savedInstanceState);

        new Handler().postDelayed(new Runnable() {
            @Override
            public void run() {
                checkPermissionEx();
            }
        },2200);
    }


    @Override
    public void submitExtraData(String info) {
        if (IS_DEBUG == true) {Log.d(TAG,"submitExtraData => " + info);}
        final String[] infos = info.split("#");
        final int type = Integer.parseInt(infos[0]);
        final String serverId = infos[1];
        final String roleId = infos[3];
        final String roleName = infos[4];
        final int roleLevel = Integer.parseInt(infos[6]);
        final int roleVipLevel = Integer.parseInt(infos[8]);
        final int roleFighting = Integer.parseInt(infos[9]);
        // type 为 4 是等级提升
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                if (type == 4) {
                    //一般在升级角色等级的时候调用。
                    if (IS_DEBUG == true) {Log.d(TAG,"上报 => " + serverId);}
                    AgXjlSDK.submitRole(serverId, roleId, roleName, roleLevel, roleVipLevel, roleFighting);
                }
            }
        });
    }

    @Override
    public void pay(String info) {
        super.pay(info);
        Log.d(TAG,info);
        final String[] infos = info.split("#");
        String serverId = infos[6];
        String roleId = infos[8];
        String cpOderId = infos[12];
        String productId = infos[0];
        int roleLevel = Integer.parseInt(infos[10]);
        String serverName = infos[7];
        String palyerName = infos[9];
        double money = Double.parseDouble( infos[3] );
        int ratio = 10;
        String goods = infos[1];
        String cpCallbackUrl = infos[13];
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                //前五个参数为必填，后面的可以为空！！！ 五个参数分别为 游戏Activity类对象,区服Id,角色ID,游戏方订单号,商品Id.
                AgXjlSDK.pay(activity, serverId, roleId, cpOderId,productId,cpCallbackUrl, roleLevel, serverName, palyerName, money, null,ratio, goods);
            }
        });
    }

    @Override
    public void sdkInit(){
        Log.d(TAG,"sdkInit");
    }

    private void initSdk(){
        if (IS_DEBUG == true) { Log.d(TAG,"initSdk====>");}
        AgXjlSDK.initSDK(this, new SdkInitListener() {
            @Override
            public void onSuccess(boolean b) {
                if(b){
                    if (IS_DEBUG == true) {Log.d(TAG,"初始化成功");}
                    GameHelper.callLuaFunction("sdkBackInit", 0, "");
                }
            }
            @Override
            public void onFailure(int i, String s) {
                Log.d(TAG,"初始化失败"+ i +  " =》 " + s);
            }
        });
    }

    @Override
    public  void login(){
        AgXjlSDK.login(new MountainSdkLoginListener() {
            @Override
            public void onLoginSucess(String openId, String sign) {
                Log.d(TAG,"onLoginSucess");
                //Toast.makeText(activity,"login success:openId:"+openId+"&sign:"+sign,Toast.LENGTH_SHORT).show();
                String userName = "";
                long timestamp = System.currentTimeMillis();
                String timeStamp = String.valueOf(timestamp);
                String token = sign;
                String info = openId + "#" + userName + "#"
                        + token + "##" + timeStamp;
                GameHelper.callLuaFunction("sdkBackLogin", 1, info);
            }
            @Override
            public void onLoginCancelled() {
                if (IS_DEBUG == true) {Log.d(TAG,"onLoginCancelled");}
                GameHelper.callLuaFunction("sdkBackSwitchAccount", 2, "sdk用户切换账号");
            }
        });
    }

    @Override
    public void onPause() {
        super.onPause();
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                AgXjlSDK.onPause();   // 需要添加的adjust代码
            }
        });
    }

    @Override
    public void onResume() {
        super.onResume();
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                AgXjlSDK.onResume();
            }
        });
    }

    //申请权限
    public void checkPermissionEx() {
        //https://github.com/getActivity/XXPermissions
        /**
         *   Manifest.permission.WRITE_SETTINGS,
         *                     Manifest.permission.WRITE_EXTERNAL_STORAGE,
         *                     Manifest.permission.READ_PHONE_STATEcls,
         */

        String[] permissions  = new String[]{
                Manifest.permission.READ_PHONE_STATE,
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.WRITE_EXTERNAL_STORAGE
        };

        XXPermissions.with(this)
                .constantRequest()
                .permission(permissions)
                .request(new OnPermission() {
                    @Override
                    public void hasPermission(List<String> granted, boolean all) {
                        if (all) {
                            initSdk();
                        } else {
                            Log.d(TAG,"获取权限成功，部分权限未正常授予");
                        }
                    }
                    @Override
                    public void noPermission(List<String> denied, boolean quick) {
                        if (quick) {
                            Log.d(TAG,"被永久拒绝授权，请手动授予");
                            // 如果是被永久拒绝就跳转到应用权限系统设置页面
                            XXPermissions.startPermissionActivity(activity, denied);
                        } else {
                            Log.d(TAG,"获取存储和拍照权限失败");
                        }
                    }
                });
    }


    // 获取渠道
    @Override
    public String getChannel(){
        return "agxjl";
    }

}
