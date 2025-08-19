%%----------------------------------------------------
%% 运营活动_女神试炼
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
%% 版本号
-define(M_HOLIDAY_VALENTINE_BOSS_VER, 1).                  %% 版本号

-define(holiday_valentine_boss_buy_loss1, holiday_valentine_boss_data:get_const(holiday_valentine_boss_buy_loss1)).  %% 购买第一次所需资产
-define(holiday_valentine_boss_buy_loss2, holiday_valentine_boss_data:get_const(holiday_valentine_boss_buy_loss2)).  %% 购买第二次所需资产


%% 运营活动_女神试炼数据结构
-record(m_holiday_valentine_boss, {
      %% 版本号
      ver = ?M_HOLIDAY_VALENTINE_BOSS_VER             ::pos_integer()
      %% 当前活动id
      ,camp_id = 0                                    ::pos_integer()
      %% 唯一Id
      ,id = 0                                         ::pos_integer()
      %% 剩余挑战次数
      ,times = 0                                      ::pos_integer()
      %% 已购买次数
      ,buy_times = 0                                  ::pos_integer()
      %%上一次更新挑战次数的时间戳
      ,update_unixtime = 0                            ::pos_integer()
      %%保存信息
      ,save_list = []                                 ::list()
}).


