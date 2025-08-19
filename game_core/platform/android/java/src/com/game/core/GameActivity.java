/** 
 *   主进程 启动入口
 *
 * @author whjing2012@gmail.com
 */

package com.game.core;

import org.cocos2dx.lib.Cocos2dxActivity;

import com.tencent.bugly.crashreport.CrashReport;

import android.os.Bundle;
import android.util.Log;
import android.telephony.PhoneStateListener;
import android.telephony.SignalStrength;
import android.telephony.TelephonyManager;
import android.net.wifi.WifiManager;
import android.view.KeyEvent;
import android.content.Intent;
import android.content.Context;
import android.content.IntentFilter;
import android.content.BroadcastReceiver;
import android.content.pm.PackageManager;
// import android.os.PowerManager;

public class GameActivity extends Cocos2dxActivity {

	// --------------------------------
	private static int m_signal_strength;
	private TelephonyManager m_tel_mgr;
	private MyPhoneStateListener m_myListener;
	private WifiManager m_wifiManager;
	private static int m_battery_level;
	// private PowerManager.WakeLock m_WakeLock;
	
    @Override
    protected void onCreate(final Bundle savedInstanceState) {
        Log.d(TAG, "===================onCreate()=======start====");
		// PowerManager pm = (PowerManager) getSystemService(Context.POWER_SERVICE);
    	// m_WakeLock = pm.newWakeLock(PowerManager.SCREEN_BRIGHT_WAKE_LOCK,"sy_zsry");
    	// m_WakeLock.acquire();

        // bugly 初始化，调试期间可以先注释掉
		//CrashReport.initCrashReport(this.getApplicationContext(), "f042fa53ac", false);
        GameHelper.init(this);
        super.onCreate(savedInstanceState);
		AudioRecorder.getInstance().setCurrentActivity(this);

		// receive signal and wifi setting
		registerReceiver(new BatteryBroadcastReceiver(), new IntentFilter(
				Intent.ACTION_BATTERY_CHANGED));
		m_myListener = new MyPhoneStateListener();
		m_tel_mgr = (TelephonyManager) getSystemService(Context.TELEPHONY_SERVICE);
		m_wifiManager = (WifiManager) this.getApplicationContext().getSystemService(Context.WIFI_SERVICE);

        Log.d(TAG, "===================onCreate()=======end====");
    }

	// protected void onDestroy()
    // {
    //     super.onDestroy();
    //     if(m_WakeLock != null) {
    //         m_WakeLock.release();
	// 		m_WakeLock = null;
    //     }
    // }

	// protected void onPause()
    // {
    //     super.onPause();
    //     if(m_WakeLock != null)
    //     {
    //         m_WakeLock.release();
    //         m_WakeLock = null;
    //     }
    // }

    // protected void onResume()
    // {
    //     super.onResume();
    //     if(m_WakeLock == null)
    //     {
    //         PowerManager pm = (PowerManager)getSystemService(Context.POWER_SERVICE);
    //         m_WakeLock = pm.newWakeLock(PowerManager.SCREEN_BRIGHT_WAKE_LOCK, "sy_zsry");
    //         m_WakeLock.acquire();
    //     }
    // }
    
    protected void onLoadNativeLibraries() {
        try {
			// System.loadLibrary("fmodex");
			//System.loadLibrary("baseapi");
			//System.loadLibrary("msc");
			//System.loadLibrary("Bugly");
        } catch (Exception e) {
            e.printStackTrace();
        }
        super.onLoadNativeLibraries();
    }
    
    public Bundle getBundle(){
		try {
            return getPackageManager().getApplicationInfo(getPackageName(), PackageManager.GET_META_DATA).metaData;
		} catch (Exception e) {
            return null;
        }
    }

	public static int getSignalStrength() {
		return m_signal_strength;
	}

	public WifiManager getWifiManager() {
		return m_wifiManager;
	}

	public static int getBatteryLevel() {
		return m_battery_level;
	}

	private class MyPhoneStateListener extends PhoneStateListener {
		// Get the Signal strength from the provider, each tiome there is an
		@Override
		public void onSignalStrengthsChanged(SignalStrength signalStrength) {
			super.onSignalStrengthsChanged(signalStrength);
			m_signal_strength = signalStrength.getGsmSignalStrength();
		}
	};

	class BatteryBroadcastReceiver extends BroadcastReceiver {

		@Override
		public void onReceive(Context context, Intent intent) {

			if (intent.getAction().equals(Intent.ACTION_BATTERY_CHANGED)) {

				m_battery_level = intent.getIntExtra("level", 0);
				int scale = intent.getIntExtra("scale", 100);
			}
		}
	}

    // 获取应用名
    public String getApplicationName() { 
        try { 
            PackageManager packageManager = getApplicationContext().getPackageManager(); 
            return (String)packageManager.getApplicationLabel(packageManager.getApplicationInfo(getPackageName(), 0)); 
        } catch (Exception e) { 
        } 
        return "";
    } 

    //--------------- sdk 相关接口 各SDK可以重写实现 -----------------------
    // SDK初始化
    public void sdkInit(){}
    
	// 角色登录
	public void login() {}

	// 切换账号
	public void switchAccount() {}

	// 判断能否切换账号
	public boolean isSwitchAccount() {
        return false;
	}

	// 判断能否显示用户中心
	public boolean isShowAccountCenter() {
        return false;
	}

    // 获取渠道信息
    public String getChannel(){
        return "";
    }

	// 显示用户中心
	public void showAccountCenter() {}

    // SDK数据提交
	public void submitExtraData(String info) {}

	// 充值 接口
	public void pay(String info) {}

    // 退出接口
    public void exit() {}

    // sdk退出接口
    public void sdkexit() {}

    // 云热SDK自定义事件接口
    public void trackingIOEvent(String eventName, String info) {}

    // 手机绑定
    public void bindPhone(String number, String code){}

    public String getBindPhone(){
        return "";
    }

    public String callFunc(String funname, String arg1, int arg2, float arg3, String arg4){
        return "";
    }
}
