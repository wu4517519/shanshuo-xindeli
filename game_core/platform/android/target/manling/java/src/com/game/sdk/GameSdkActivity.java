package com.game.sdk;

import android.content.Intent;
import android.content.res.Configuration;
import android.os.Bundle;
import android.util.Log;
import android.view.KeyEvent;
import android.widget.Toast;

import com.game.core.GameActivity;
import com.game.core.GameHelper;
import com.u8.sdk.IU8SDKListener;
import com.u8.sdk.InitResult;
import com.u8.sdk.PayParams;
import com.u8.sdk.PayResult;
import com.u8.sdk.UserExtraData;
import com.u8.sdk.plugin.U8Analytics;
import com.u8.sdk.verify.UToken;
import com.usdk.UCode;
import com.usdk.UPay;
import com.usdk.USDK;
import com.usdk.UUser;

public class GameSdkActivity extends GameActivity {

	@Override
	protected void onCreate(final Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
    }

    public void sdkInit(){
		// TODO: ↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓
		// 1.第一步，拷贝以下整段到主Activity的Oncreate中，添加sdk回调监听并相应修改为游戏逻辑
		USDK.getInstance().setSDKListener(new IU8SDKListener() {
			@Override
			public void onResult(final int code, final String message) {

				USDK.getInstance().runOnMainThread(new Runnable() {

					@Override
					public void run() {
						// Toast.makeText(MainActivity.this, message,
						// Toast.LENGTH_SHORT).show();
						Log.d("USDK", "onResult:" + message);
						switch (code) {
						case UCode.CODE_INIT_SUCCESS:
							GameHelper
									.callLuaFunction("sdkBackInit", 0, "SDK初始化成功");
							break;
						case UCode.CODE_INIT_FAIL:
							GameHelper
									.callLuaFunction("sdkBackInit", 1, "SDK初始化失败");
							break;
						case UCode.CODE_LOGIN_FAIL:
							GameHelper.callLuaFunction("sdkBackInfo", code, "登录失败");
							break;
						case UCode.CODE_SHARE_SUCCESS:
							GameHelper.callLuaFunction("sdkBackInfo", code, "分享成功");
							break;
						case UCode.CODE_SHARE_FAILED:
							GameHelper.callLuaFunction("sdkBackInfo", code, "分享失败");
							break;
						case UCode.CODE_LOGOUT_SUCCESS:
							U8Analytics.getInstance().logout();
							break;
						default:
							GameHelper
									.callLuaFunction("sdkBackInfo", code, message);
						}
					}
				});

			}

			@Override
			public void onLoginResult(String result) {
				Log.d("USDK", "The sdk login result is " + result);
			}

			// UServer登录认证成功的回调，这里就可以将结果通知到游戏中，游戏客户端进行登录操作了。
			@Override
			public void onAuthResult(final UToken authResult) {
				GameSdkActivity.this.runOnUiThread(new Runnable() {

					@Override
					public void run() {
						if (authResult.isSuc()) {
							// TODO: 1.1
							// 登陆并获取token成功，此处客户端把token和userid发给游服进行登陆验证
							String info = authResult.getUserID() + "#" + authResult.getUsername() + "#"
									+ authResult.getToken();
							GameHelper.callLuaFunction("sdkBackLogin", 1, info);
							;
						} else {
							GameHelper.callLuaFunction("sdkBackLogin", 0,
									"获取Token失败");
						}
					}
				});
			}

			// SDK切换账号成功的回调，游戏中收到这个回调，需要退出到登录界面，重新登录.
			@Override
			public void onSwitchAccount() {
				GameSdkActivity.this.runOnUiThread(new Runnable() {
					@Override
					public void run() {
						// TODO: 1.2 切换平台账号，游戏需要退出到登陆界面
						GameHelper.callLuaFunction("sdkBackSwitchAccount", 3,
								"切换帐号成功");
					}
				});
			}

			// SDK切换账号并登录成功的回调。用户已经切换到另一个账号，需要退出到登录界面并提示登陆成功。
			@Override
			public void onSwitchAccount(String result) {
				GameSdkActivity.this.runOnUiThread(new Runnable() {
					@Override
					public void run() {
						// TODO: 1.3 切换平台账号，游戏需要退出到登陆界面
						GameHelper.callLuaFunction("sdkBackSwitchAccount", 2,
								"切换帐号并登录成功");
					}
				});
			}

			// SDK登出或者SDK登录会话实效的回调，需要退出到登录界面
			@Override
			public void onLogout() {
				GameSdkActivity.this.runOnUiThread(new Runnable() {
					@Override
					public void run() {
						// TODO: 1.4 切换退出帐号，游戏需要退出到登陆界面
						GameHelper.callLuaFunction("sdkBackSwitchAccount", 1,
								"个人中心退出帐号成功");
					}
				});
			}

			// 该接口给单机游戏使用，网游不用实现。单机游戏通过这个接口，表示支付成功，给玩家发道具
			@Override
			public void onPayResult(final PayResult result) {
				// 不管
			}

			// 这个接口暂时无用处
			@Override
			public void onInitResult(InitResult result) {
				// 不管
			}

			// 自定义数据()
			@Override
			public void onCustomData(String arg0) {
				// 不管
			}

		});

		USDK.getInstance().init(GameSdkActivity.this);
		USDK.getInstance().onCreate();
	}

	// TODO: 2. 直接拷贝并修改对应逻辑，SDK的退出游戏确认框(必须实现)
	public void exit() {
		if (UUser.getInstance().isSupport("exit")) {
            Log.i("USDK", "=====>sdk---exit");
			USDK.getInstance().runOnMainThread(new Runnable() {
				@Override
				public void run() {
					UUser.getInstance().exit();
				}
			});
		} else {
            Log.i("SDK", "=====>lua---exit");
			GameHelper.callLuaFunction("sdkBackGamePopExitDialog", 0, "退出游戏");
		}
	}

	// TODO: 3. 以下至文件尾的函数代码直接拷贝到主Activity即可 (必须实现)
	@Override
	public void onActivityResult(int requestCode, int resultCode, Intent data) {
		USDK.getInstance().onActivityResult(requestCode, resultCode, data);
		super.onActivityResult(requestCode, resultCode, data);
	}

	@Override
	public void onStart() {
		USDK.getInstance().onStart();
		super.onStart();
	}

	@Override
	public void onPause() {
		USDK.getInstance().onPause();
		super.onPause();
	}

	@Override
	public void onResume() {
		USDK.getInstance().onResume();
		super.onResume();
	}

	@Override
	public void onNewIntent(Intent newIntent) {
		USDK.getInstance().onNewIntent(newIntent);
		super.onNewIntent(newIntent);
	}

	@Override
	public void onStop() {
		USDK.getInstance().onStop();
		super.onStop();
	}

	@Override
	public void onDestroy() {
		USDK.getInstance().onDestroy();
		super.onDestroy();
	}

	@Override
	public void onRestart() {
		USDK.getInstance().onRestart();
		super.onRestart();
	}

	@Override
	public void onConfigurationChanged(Configuration newConfig) {
		super.onConfigurationChanged(newConfig);

	}

	// 如果是unity开发的游戏，需要把onBackPressed和onKeyDown注释掉
	@Override
	public void onBackPressed() {
		Log.i("USDK", "OnBackPressed.");
		USDK.getInstance().onBackPressed();
        this.exit();
	}

	@Override
	public boolean onKeyDown(int keyCode, KeyEvent event) {
		Log.i("USDK", "OnKeyDown:" + keyCode + ":" + KeyEvent.KEYCODE_BACK);
		if (keyCode == KeyEvent.KEYCODE_BACK) {
            this.exit();
            return true;
		}
		return super.onKeyDown(keyCode, event);
	}

    @Override
    public boolean dispatchKeyEvent(KeyEvent event) {
        if (event.getKeyCode() == KeyEvent.KEYCODE_BACK
                && event.getAction() == KeyEvent.ACTION_DOWN
                && event.getRepeatCount() == 0) {            
            this.exit();
            return true;
        }
        return super.dispatchKeyEvent(event);
    }

	// 角色登录
	public void login() {
		USDK.getInstance().runOnMainThread(new Runnable() {
			@Override
			public void run() {
				UUser.getInstance().login();
			}
		});
	}

	// 切换账号
	public void switchAccount() {
		USDK.getInstance().runOnMainThread(new Runnable() {
			@Override
			public void run() {
				UUser.getInstance().logout();
				// UUser.getInstance().switchLogin();
			}
		});
	}

	// 判断能否切换账号
	public boolean isSwitchAccount() {
		// return UUser.getInstance().isSupport("switchLogin");
        return true;
	}

	// 判断能否显示用户中心
	public boolean isShowAccountCenter() {
		return UUser.getInstance().isSupport("showAccountCenter");
	}

	// 显示用户中心
	public void showAccountCenter() {
		if (isShowAccountCenter()) {
			USDK.getInstance().runOnMainThread(new Runnable() {
				@Override
				public void run() {
					UUser.getInstance().showAccountCenter();
				}
			});

		}
	}

    // 获取渠道信息
    public String getChannel(){
        return USDK.getInstance().getCurrChannel() + "";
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
        UserExtraData extraData = new UserExtraData();
        extraData.setDataType(Integer.parseInt(infos[0]));
        extraData.setServerID(Integer.parseInt(infos[1]));
        extraData.setServerName(infos[2]);
        extraData.setRoleID(infos[3]);
        extraData.setRoleName(infos[4]);
        if(infos[5].equals("0")){
            extraData.setRoleCTime("0");
        }else{
            extraData.setRoleCTime(infos[5] + "000");
        }
        extraData.setRoleLevel(infos[6]);
        extraData.setMoneyNum(Integer.parseInt(infos[7]));
        UUser.getInstance().submitExtraData(extraData);
	}

	// 充值 接口
	public void pay(String info) {
        String[] infos = info.split("#");
        final PayParams params = new PayParams();
        /**
         * 充值商品ID，游戏内的商品ID 注意，这里的productid需要传后台配置对应的充值金额
         * 比如productId为1，对应充值6元。 为2，对应充值10元。 同时把映射表提交给发行这边，用来后台配置。
         */
        params.setProductId(infos[0]);
        params.setProductName(infos[1]); // 商品名称，比如100元宝，500钻石...
        params.setProductDesc(infos[2]);// 商品描述，比如 充值100元宝，赠送20元宝
        params.setPrice(Integer.parseInt(infos[3])); // 充值金额(单位：元)
        params.setBuyNum(Integer.parseInt(infos[4]));// 购买数量，一般都是1
        params.setCoinNum(Integer.parseInt(infos[5])); // 玩家当前身上剩余的游戏币
        params.setServerId(infos[6]);// 玩家所在服务器的ID
        params.setServerName(infos[7]);// 玩家所在服务器的名称
        params.setRoleId(infos[8]);// 玩家角色ID	
        params.setRoleName(infos[9]);// 玩家角色名称		
        params.setRoleLevel(Integer.parseInt(infos[10]));// 玩家角色等级
        params.setVip(infos[11]);// 玩家vip等级
        params.setExtension(infos[12]);// 看游服是否需要，充值成功后原样返回给服务端
        USDK.getInstance().runOnMainThread(new Runnable() {
            @Override
            public void run() {
                /** 调用支付接口 */
                UPay.getInstance().pay(GameSdkActivity.this, params);
            }
        });
	}
}
