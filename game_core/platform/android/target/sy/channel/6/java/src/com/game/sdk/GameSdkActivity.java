package com.game.sdk;

import android.content.Intent;
import android.content.res.Configuration;
import android.os.Bundle;
import android.util.Log;
import android.view.KeyEvent;
import android.widget.Toast;
import java.util.Map;
import java.util.HashMap;
import android.telephony.TelephonyManager;
import android.content.Context;

import com.game.core.GameActivity;
import com.game.core.GameHelper;

import com.shiyue.game.common.Syyx;
import com.shiyue.game.common.ApiListenerInfo;
import com.shiyue.game.common.ExitListener;
import com.shiyue.game.common.InitListener;
import com.shiyue.game.common.LoginMessageInfo;
import com.shiyue.game.common.RealNameListener;
import com.shiyue.game.common.RegisterMessage;
import com.shiyue.game.http.ApiRequestListener;
import com.shiyue.game.user.LoginInfo;
import com.shiyue.game.user.ResultAndMessage;
import com.shiyue.game.user.BindMessage;
import com.shiyue.game.pay.SjyxPaymentInfo;
import com.shiyue.game.config.AppConfig;
import com.ss.android.common.applog.TeaAgent;
import com.ss.android.common.applog.TeaConfigBuilder;
import com.ss.android.common.applog.AppLog;
import com.ss.android.common.lib.AppLogNewUtils;
import com.ss.android.common.lib.EventUtils;
import com.ss.android.common.util.EventsSender;

import com.reyun.sdk.TrackingIO;

public class GameSdkActivity extends GameActivity {

    protected int syAppId;
    protected String syAppKey;
    protected String channel;
    protected String pay_flag;
    protected String trackingIOKey;
    
    private String wx_appid = "wxeb1e75cd08c3db2b";
    private String wx_secret = "0d6cb65457506c4bd8fa2902ee1764d9";
    private String qq_appid = "101441110";
    private String qq_appkey = "32fef0db599f31cc93c859f62973c7e8";
    private String account = "";

	@Override
	protected void onCreate(final Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
        //初始化
        Log.i("sygame", "SDK初始化");
        Syyx.initInterface(GameSdkActivity.this, getApplication(), false,
                new InitListener() {
                    @Override
                    public void Success(String msg) {
                        Log.i("sygame", "SDK初始化成功:" + msg);
                        GameHelper.callLuaFunction("sdkBackInit", 0, "SDK初始化成功");

                    }

                    @Override
                    public void fail(String msg) {
                        Log.i("sygame", "SDK初始化失败:" + msg);
                        GameHelper.callLuaFunction("sdkBackInit", 1, "SDK初始化失败");
                    }

                });
        Syyx.registerWXParameter(wx_appid, wx_secret);
        Syyx.registerQQParameter(qq_appid, qq_appkey);
        // 热云SDK初始化
        // TrackingIO.initWithKeyAndChannelId(getApplicationContext(), trackingIOKey, getChannel());
        initTrackingIO();
        initTeaAgent();
    }

    // 获取热云key
    private void initTrackingIO(){
        String reyueKey = Syyx.getReyunKey();
        if (reyueKey != null && !reyueKey.equals("")){
            TrackingIO.initWithKeyAndChannelId(getApplicationContext(), reyueKey, getChannel());
        }
    }

    // 头条
    private void initTeaAgent(){
        //头条 debug模式下通过logViewer查看日志
        EventsSender.inst().setHost("10.2.203.205:10304");
        EventsSender.inst().setSenderEnable(true);
        TeaAgent.init(TeaConfigBuilder.create(this)
                .setAppName("zsry")
                .setChannel("10046")
                .setAid(150165)
                .createTeaConfig());
        AppLog.setDebug(false);
    }

    //生命周期
    @Override
	protected void onRestart() {
		// TODO Auto-generated method stub
		super.onRestart();
		Syyx.onRestart(this);
	}

	@Override
	protected void onResume() {
		// TODO Auto-generated method stub
		super.onResume();
		Syyx.onResume(this);
        TeaAgent.onResume(this);
	}

	@Override
	protected void onPause() {
		// TODO Auto-generated method stub
		super.onPause();
		Syyx.onPause(this);
        TeaAgent.onPause(this);
	}

	@Override
	protected void onStop() {
		// TODO Auto-generated method stub
		super.onStop();
		Syyx.onstop(this);
	}

	@Override
	protected void onDestroy() {
		// TODO Auto-generated method stub
		super.onDestroy();
        if (Syyx.broadReceiver!=null) {
            unregisterReceiver(Syyx.broadReceiver);
        }
		Syyx.onDestroy(this);
		Syyx.applicationDestroy(this);
	}

	@Override
	protected void onNewIntent(Intent intent) {
		// TODO Auto-generated method stub
		super.onNewIntent(intent);
		Syyx.onNewIntent(intent);
	}

	@Override
	protected void onActivityResult(int requestCode, int resultCode, Intent data) {
		super.onActivityResult(requestCode, resultCode, data);
		Syyx.onActivityResult(GameSdkActivity.this, requestCode, resultCode, data);
	}

    // 返回按钮处理
    @Override
    public boolean onKeyDown(int keyCode, KeyEvent event) {
        if (keyCode == KeyEvent.KEYCODE_BACK) {

            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    Syyx.exit(GameSdkActivity.this, new ExitListener() {

                        @Override
                        public void fail(String msg) {
                            // TODO Auto-generated method stub
                            Log.i("sygame", "-----"+ msg);
                        }

                        @Override
                        public void ExitSuccess(String msg) {
                            // TODO Auto-generated method stub
                            Log.i("sygame",msg);
                            if("exit".equals(msg)){
                                System.exit(0);
                            }
                        }
                    });
                }
            });

            return true;
        }
        return super.onKeyDown(keyCode, event);
    }

    @Override
    public boolean dispatchKeyEvent(KeyEvent event) {
        Log.i("sygame", "dispatchKeyEvent-----"+ event.getKeyCode());
        if (event.getKeyCode() == KeyEvent.KEYCODE_BACK
                && event.getAction() == KeyEvent.ACTION_DOWN
                && event.getRepeatCount() == 0) {            
			GameHelper.callLuaFunction("sdkBackGamePopExitDialog", 0, "退出游戏");
            return true;
        }
        return super.dispatchKeyEvent(event);
    }

    // 获取渠道
    public String getChannel(){
        return Syyx.getChannelId();
    }

	// 角色登录
	public void login() {
        //登陆接口
        //
        LoginInfo loginInfo = new LoginInfo();
        loginInfo.setServer_id("");
        loginInfo.setOritation("landscape");// landscape
        Syyx.login(GameSdkActivity.this, loginInfo, new ApiListenerInfo() {

            @Override
            public void onSuccess(Object obj) {
                if (obj != null) {
                    LoginMessageInfo data = (LoginMessageInfo) obj;
                    String result = data.getResult();
                    String msg = data.getMessage();
                    String userName = data.getUserName();
                    String uid = data.getUid();
                    String timeStamp = data.getTimestamp();
                    //							String sign = data.getSign();
                    String token = data.getToken();
                    EventUtils.setLogin("gameaccount", true);
                    TeaAgent.setUserUniqueID(uid);

                    if(result.equals("success")){

                        account = uid;
                        Log.i("sygame", "登录结果" + "result:" + result + "|msg:"
                                + msg + "|username:" + userName + "|uid:"
                                + uid + "|timeStamp:" + timeStamp
                                + "|sign:" + "|token" + token);
                        String info = uid + "#" + userName + "#"
                            + token + "##" + timeStamp;
                        GameHelper.callLuaFunction("sdkBackLogin", 1, info);

                    }else{
                        GameHelper.callLuaFunction("sdkBackLogin", 0,"sdk登录失败，请重新登录");
                    }
                }

            }
             @Override
             public void onRegistFail(String msg) {
                 Log.d(TAG,"onRegistFail  obj= " +msg);
                 super.onRegistFail(msg);

             }
             @Override
             public void onRegistSucces(Object obj) {
                 RegisterMessage registerMessage = (RegisterMessage) obj;
                 Log.d(TAG,"onRegistSucces  result = " +registerMessage.getResult()+" method = "+registerMessage.getRegisterMethod());
                 EventUtils.setRegister(registerMessage.getRegisterMethod(), true);
                 super.onRegistSucces(obj);

             }
        });
    }

    // 退出接口
    public void sdkexit(){
        TeaAgent.setUserUniqueID(null);
        Syyx.exit(GameSdkActivity.this, new ExitListener() {
            @Override
            public void fail(String msg) {
            }

            @Override
            public void ExitSuccess(String msg) {
            }
        });
    }

	// TODO: 5. 从游戏端调用 提交游戏数据(必需实现)
	/**
	 * Note: 部分渠道要求在 选择服务器，创建角色，登录游戏，角色升级，退出游戏
	 * 等时刻，必须要上报游戏中玩家数据，以便渠道后台统计用户数据。所以，游戏层需要在特定的地方多次调用该方法。 该方法将调用的时机分为几种类型：
	 * 1：选择服务器 2：创建角色 3：进入游戏 4：等级提升 5：退出游戏
	 * 
	 * 所以在上面5个地方，都需要调用 UUser.getInstance().submitExtraData(UserExtraData
	 * extraData)
	 * 
	 * 其中，UserExtraData就是游戏内玩家的数据，比如在选择服务器时，extraData中的dataType为1；创建角色的时候，
	 * dataType为2；进入游戏时，dataType为3；等级提升时，dataType为4；退出游戏时，dataType为5
	 * 
	 * 选择服务器时，因为还没有进入游戏，无法知道角色数据，extraData中只需要传入服务器信息即可。
	 * 
	 */
	public void submitExtraData(String info) {
        String[] infos = info.split("#");
        int type = Integer.parseInt(infos[0]);
        //  	//角色数据上报  301注册  302 进入游戏 303  升级
        if(type == 2){
            TrackingIO.setRegisterWithAccountID (((TelephonyManager) this.getSystemService(Context.TELEPHONY_SERVICE)).getDeviceId());
            HashMap<String, Object> params = new HashMap<String, Object>();
            params.put("role_name",infos[4]);
            params.put("role_id",infos[3]);
            params.put("account",account);
            params.put("srv_id",infos[1]);
            params.put("srv_name",infos[2]);
            params.put("role_level",infos[6]);
            Syyx.setExtData(GameSdkActivity.this,params,301);
        }else if(type == 3){
            // TrackingIO.setLoginSuccessBusiness (account);
            HashMap<String, Object> params = new HashMap<String, Object>();
            params.put("role_name",infos[4]);
            params.put("role_id",infos[3]);
            params.put("account",account);
            params.put("srv_id",infos[1]);
            params.put("srv_name",infos[2]);
            params.put("role_level",infos[6]);
            Syyx.setExtData(GameSdkActivity.this,params,302);
        }else if(type == 4){
            HashMap<String, Object> params = new HashMap<String, Object>();
            params.put("role_name",infos[4]);
            params.put("role_id",infos[3]);
            params.put("account",account);
            params.put("srv_id",infos[1]);
            params.put("srv_name",infos[2]);
            params.put("role_level",infos[6]);
            params.put("to_lev",infos[6]);
            Syyx.setExtData(GameSdkActivity.this,params,303);
            EventUtils.setUpdateLevel(Integer.parseInt(infos[6]));
        }
    }

	// 充值 接口
	public void pay(String info) {
        final String[] infos = info.split("#");
        // 充值
        final String payFlag = "gmry_" + getChannel(); 
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                SjyxPaymentInfo payInfo = new SjyxPaymentInfo();
                payInfo.setExtraInfo(infos[12] + "$$" + payFlag);// 额外信息
                payInfo.setServerId(infos[6]);
                payInfo.setAmount(infos[3]);
                // payInfo.setAmount(0.01 + "");
                payInfo.setSubject(infos[1]);
                // payInfo.setNotifyUrl("http://s1.sytest.huanxiang.shiyuegame.com/api.php/pf/sygame/callback/");
                payInfo.setNotifyUrl("http://"+infos[13]+"/api.php/pf/sygame/pay/");
                payInfo.setProductId(infos[0]);
                payInfo.setAccountId(AppConfig.Account_id);
                payInfo.setRoleid(infos[8]);
                
                EventUtils.setCheckout("元宝", infos[3]+"元宝", infos[0], Integer.parseInt(infos[3]), true, "元宝", "CNY", true);


                Syyx.payment(GameSdkActivity.this, payInfo, new ApiListenerInfo() {

                    @Override
                    public void onSuccess(Object obj) {
                        if (obj != null) {
                            // LoginMessageInfo login=(LoginMessageInfo) obj;
                            Log.i("sygame", "充值成功" + obj.toString());
                        }

                    }

                });
            }
        });
    }

    // 云热SDK自定义事件接口
    public void trackingIOEvent(String eventName, String info) {
        final String[] infos = info.split("#");
        HashMap<String, Object> extra = new HashMap<String, Object>();
        int len = infos.length / 2;
        for(int i = 0; i < len; i++){
            extra.put(infos[i], infos[i+1]);
        }
        TrackingIO.setEvent(eventName, extra);
    }

    // 手机绑定
    public void bindPhone(String number, String code){
        if(code == null || code.equals("")){
            Syyx.bindPhoneNumberGetCode(this, number, new ApiRequestListener(){
                public void onSuccess(Object obj){
                    if(obj != null){
                        ResultAndMessage msg = (ResultAndMessage) obj;
                        if(msg.getResult()){
                            GameHelper.callLuaFunction("bindPhoneBack", 0, msg.getMessage());
                        }else{
                            GameHelper.callLuaFunction("bindPhoneBack", 1, msg.getMessage());
                        }
                    }else{
                        GameHelper.callLuaFunction("bindPhoneBack", 1,"获取短信失败，请重试");
                    }
                }
                public void onError(int  statusCode){
                    GameHelper.callLuaFunction("bindPhoneBack", 1,"链接出错，请重试");
                }
            });
        }else{
            Syyx.bindPhoneNumber(this, number, code, new ApiRequestListener(){
                public void onSuccess(Object obj){
                    if(obj != null){
                        BindMessage msg = (BindMessage) obj;
                        if(msg.getResult()){
                            GameHelper.callLuaFunction("bindPhoneBack", 0, msg.getMessage());
                        }else{
                            GameHelper.callLuaFunction("bindPhoneBack", 1, msg.getMessage());
                        }
                    }else{
                        GameHelper.callLuaFunction("bindPhoneBack", 1,"绑定失败，请重试");
                    }
                }
                public void onError(int  statusCode){
                    GameHelper.callLuaFunction("bindPhoneBack", 1,"链接出错，请重试");
                }
            });
        }
    }

    // 获取绑定手机号
    public String getBindPhone(){
        return Syyx.getBindPhoneNumber();
    }

    public String callFunc(String funname, String arg1, int arg2, float arg3, String arg4){
        if (funname.equals("displayRealNameWindow")) {
            Syyx.DisplayRealNameWindow(this, new RealNameListener() {
                @Override
                public void Success(String msg) {
                    GameHelper.callLuaFunction("sdkBackRealName", 1,"认证成功");
                }
                @Override
                public void fail(String msg) {

                }
            });
        }
        return "";
    }

}
