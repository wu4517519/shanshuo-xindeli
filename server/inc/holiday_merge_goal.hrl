%%----------------------------------------------------
% 合服目标相关
%% @author linguohui
%%----------------------------------------------------
%% 版本号
-define(MERGE_GOAL_VER, 1).               %%版本号

-define(base_max_score, holiday_merge_goal_data:get_const(base_max_score)).  %%基础热度
-define(goal_base_id, holiday_merge_goal_data:get_const(goal_base_id)).      %%合服积分id
-define(goal_gift_id, holiday_merge_goal_data:get_const(goal_gift_id)).      %%合服礼包id
-define(goal_score, holiday_merge_goal_data:get_const(goal_score)).  %%礼包增加积分

%% 合服目标数据
-record(m_merge_goal, {
      %% 版本号
      ver = ?MERGE_GOAL_VER             ::pos_integer()
      %% 当前活动id
      ,camp_id = 0                      ::pos_integer()
      %% 已领取奖励id
      ,reward = []                      ::list()
}).


