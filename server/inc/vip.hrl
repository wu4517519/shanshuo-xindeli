%%----------------------------------------------------
% VIP相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------
%% 版本号
-define(VIP_VER, 2).

%% 累充奖励状态
-define(vip_tired_charge_status_none, 0).        % 不可领取
-define(vip_tired_charge_status_reward, 1).      % 可领取
-define(vip_tired_charge_status_gain, 2).        % 已领取

%% vip数据
-record(m_vip, {
      %% 版本号
      ver = ?VIP_VER
      %% 等级
      ,lev = 0
      %% 已领取等级奖励
      ,lev_reward = []
      %% 累充奖励信息
      ,tired_charge = []
}).


%% VIP基础配置数据
-record(vip_data, {
     %% 等级
     lev = 0       :: non_neg_integer()
     %% 充值
     ,gold = 0     :: non_neg_integer()
     %% 价格
     ,price  = []    :: list()
     %% 原价格
     ,old_price = []  :: list()
     %% 奖励
     ,items = []   :: list()
     %% 额外赠送
     ,ext_reward = []
}).

%% VIP特权信息
-record(vip_effect_data, { 
    %% 名称
    name = <<>>   :: bitstring()
    %% 值
    ,val = 0      :: non_neg_integer()
}).
