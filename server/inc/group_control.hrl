%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%% 跨服进程头文件
%%% @end
%%% Created : 23. 十月 2017 14:59
%%%-------------------------------------------------------------------


-ifndef(GROUP_CONTROL_H_).
-define(GROUP_CONTROL_H_, 1).

%% 跨服时空任务
-define(GROUP_CONTROL_CHAPTER, 101).   %% 地下城副本
-define(GROUP_CONTROL_RANK_MATCH, 103). %% 段位赛
-define(GROUP_CONTROL_ZS_WAR, 104). %% 众神战场

-define(GROUP_CONTROL_NO_REWARD, 0).   %% 不能领取
-define(GROUP_CONTROL_REWARD_NOT_RECEIVED, 1).  %% 可以领取
-define(GROUP_CONTROL_REWARD_RECEIVED, 2).   %% 已经领取

-record(group_control, {
    %% 服务器ID
    id = <<>>       :: bitstring()
    %% 组号
    ,group_id = 0     :: non_neg_integer()
    %% 服务器的名字
    ,name = <<>>
    %% 打通下阶段状态
    ,status = false      :: true | false
    %% 当前开通阶段
    ,step = 1         :: non_neg_integer()
    %% 本服累计获得进程值
    ,val = 0          :: non_neg_integer()
    %% 最后开通时间
    ,time = 0         :: non_neg_integer()
    %% 本阶段是否自动完成的
    ,is_auto = false      :: true | false
    %% 本服是否完成本阶段
    ,is_finished = false
    %% 附加信息
    ,ext = []         :: [any()]
}).



%%............ DATA........................

-record(group_control_data,{
    step = 0
    ,name = <<>>
    ,need_value = 0
    ,timeout_day = 0
    ,step_quest = []
    ,step_function = []
    ,step_reward = []
    ,desc = <<>>
}).

-record(group_control_quest_data, {
    quest_id
    ,desc
    ,add_value
}).

-endif.

