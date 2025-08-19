/**
 * 游戏辅助工具 c++调用java接口
 *
 * @author whjing2012@gmail.com
 */

package com.game.core;

import android.app.Activity;
import android.util.Log;
import android.telephony.TelephonyManager;
import android.text.format.Formatter;
import android.content.Context;
import org.json.JSONObject;
import java.util.Iterator;
import android.os.Build;
import android.content.Intent;
import android.net.Uri;

import android.net.wifi.WifiManager;
import android.provider.Settings.Secure;

public class GameHelper {
	
	private static GameHelper install = null;
    private static Activity sActivity = null;
    private static String TAG = "cocos2dx";

	public static GameHelper getInstance(){
		if(install == null){
			install = new GameHelper();
		}
		return install;
	}
	
	public static void init(Activity act){
		sActivity = act;
	}
	
	private static native void nativeCallLuaFunc(final String func, final int state, final String msg);
	
	public static void callLuaFunction(final String f, final int s, final String m)
    {
		GameHelper.nativeCallLuaFunc(f, s, m);
    }
	
    public static int sdkCallFunc(String funname, String arg1, int arg2, float arg3, String arg4)
    {
    	Log.d(TAG, "== sdkCallFunc ==" + funname + ",arg1:" + arg1 + ",arg2:" + String.valueOf(arg2) + ",arg3:" + String.valueOf(arg3) + ",arg4:" + arg4);
        try{
            if(funname.equals("login")){
                ((GameActivity)sActivity).login();
            }else if(funname.equals("sdkInit")){
                ((GameActivity)sActivity).sdkInit();
            }else if(funname.equals("switchAccount")){
                ((GameActivity)sActivity).switchAccount();
            }else if(funname.equals("isSwitchAccount")){
                return ((GameActivity)sActivity).isSwitchAccount() ? 1 : 0;
            }else if(funname.equals("isShowAccountCenter")){
                return ((GameActivity)sActivity).isShowAccountCenter() ? 1 : 0;
            }else if(funname.equals("showAccountCenter")){
                ((GameActivity)sActivity).showAccountCenter();
            }else if(funname.equals("exit")){
                ((GameActivity)sActivity).exit();
            }else if(funname.equals("sdkexit")){
                ((GameActivity)sActivity).sdkexit();
            }else if(funname.equals("submitExtraData")){
                ((GameActivity)sActivity).submitExtraData(arg1);
            }else if(funname.equals("pay")){
                ((GameActivity)sActivity).pay(arg1);
            }else if(funname.equals("TrackingIO_event")){
                ((GameActivity)sActivity).trackingIOEvent(arg1, arg4);
            }else if(funname.equals("freeSpace")){
                return (int)ApiForCocos2d.getInstance().freeSpace();
            }else if(funname.equals("totalSpace")){
                return (int)ApiForCocos2d.getInstance().totalSpace();
            }else if(funname.equals("wifiState")){
                return ((GameActivity)sActivity).getWifiManager().getWifiState();
            }else if(funname.equals("signalStrength")){
                return ((GameActivity)sActivity).getSignalStrength();
            }else if(funname.equals("batteryLevel")){
                return ((GameActivity)sActivity).getBatteryLevel();
            }else if(funname.equals("speechInit")){
                Speech.getInstance().init(sActivity);
            }else if(funname.equals("speechRecognize")){
                Speech.getInstance().speechRecognizeFile(arg4, arg1); 
            }else if(funname.equals("audioInit")){
                return AudioRecorder.getInstance().init(arg2, arg1) ? 1 : 0;
            }else if(funname.equals("audioStart")){
                return AudioRecorder.getInstance().start() ? 1 : 0;
            }else if(funname.equals("audioStop")){
                AudioRecorder.getInstance().stop();
            }else if(funname.equals("audioSetVolume")){
                AudioRecorder.getInstance().setVolume(arg2);
            }else if(funname.equals("audioGetVolume")){
                return AudioRecorder.getInstance().getVolume();
            }else if(funname.equals("audioIsRecording")){
                return AudioRecorder.getInstance().isRecording() ? 1 : 0;
            }else if(arg2 == 1 && funname.equals("webcam")){
                WebcamActivity.startService(sActivity, "TakePhoto", arg1, arg4, "png");
            }else if(arg2 == 2 && funname.equals("webcam")){
                WebcamActivity.startService(sActivity, "OpenPhotoGallery", arg1, arg4, "png");
            }else if(arg2 == 3 && funname.equals("webcam")){
                WebcamActivity.startService(sActivity, "TakePhoto", arg1, arg4, "jpg");
            }else if(arg2 == 4 && funname.equals("webcam")){
                WebcamActivity.startService(sActivity, "OpenPhotoGallery", arg1, arg4, "jpg");
            }else if(funname.equals("openUrl")){
                Intent i = new Intent(Intent.ACTION_VIEW);    
                i.setData(Uri.parse(arg1));  
                sActivity.startActivity(i);
            }else{
                Log.i(TAG, "sdkCallFunc_todo==" + funname);
            }
        }catch(Exception e){
            Log.i(TAG, "Exception===" + funname);
            // e.printStackTrace();
        }
        return -1;
    }
    
    public static String callFunc(String funname, String arg1, int arg2, float arg3, String arg4)
    {
    	Log.d("gamecore", "== callFunc ==" + funname + ",arg1:" + arg1 + ",arg2:" + String.valueOf(arg2) + ",arg3:" + String.valueOf(arg3) + ",arg4:" + arg4);
        try{
            if (funname.equals("idfa")) {
                TelephonyManager tm = (TelephonyManager) sActivity.getSystemService(Context.TELEPHONY_SERVICE);   
                String idfa = tm.getDeviceId();
                if (idfa == null || idfa.equals("")){
                    idfa =  Secure.getString(sActivity.getContentResolver(), Secure.ANDROID_ID);
                }
                return idfa;
            }else if (funname.equals("getuiId")) {
                return "";
            }else if(funname.equals("getDeviceName")){
                return Build.BRAND + "_" + Build.DEVICE + "(" + Build.MODEL + ")";
            }else if(funname.equals("ip")){
                return Formatter.formatIpAddress(((GameActivity)sActivity).getWifiManager().getConnectionInfo().getIpAddress());
            }else if(funname.equals("app_name")){
                return ((GameActivity)sActivity).getApplicationName();
            }else if(funname.equals("package_name")){
                return sActivity.getPackageName();
            }else if(funname.equals("package_version")){
                return sActivity.getPackageManager().getPackageInfo(sActivity.getPackageName(), 0).versionName;
            }else if(funname.equals("system_version")){
                return "android_" + android.os.Build.VERSION.RELEASE;
            }else if(funname.equals("carrier_name")){
                TelephonyManager tm = (TelephonyManager)sActivity.getSystemService(Context.TELEPHONY_SERVICE);
                String imsi = tm.getSubscriberId();
                if(imsi == null || imsi.equals("")){
                    return "无卡";
                }else if(imsi.startsWith("46000") || imsi.startsWith("46002")){//因为移动网络编号46000下的IMSI已经用完，所以虚拟了一个46002编号，134/159号段使用了此编号 //中国移动
                    return "中国移动";
                }else if(imsi.startsWith("46001")){//中国联通
                    return "中国联通";
                }else if(imsi.startsWith("46003")){
                    return "中国电信";
                }else{
                    return "其它";
                }
            }else if(funname.equals("channel")){
                return ((GameActivity)sActivity).getChannel();
            }else if(funname.equals("bindPhone")){
                ((GameActivity)sActivity).bindPhone(arg1, arg4);
            }else if(funname.equals("getBindPhone")){
                return ((GameActivity)sActivity).getBindPhone();
            }else{
                return ((GameActivity)sActivity).callFunc(funname, arg1, arg2, arg3, arg4);
            }
        }catch(Exception e){
            // e.printStackTrace();
            Log.i(TAG, "Exception===" + funname);
            return "error";
        }
    	return "";
    }

    public static void speechRecognize(String key, byte[] data, int len)
    {
        Log.v(TAG, key + "==" + data.length + "===" + len);
        Speech.getInstance().speechRecognize(key, data);   
    }
}
