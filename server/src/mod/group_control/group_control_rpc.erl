%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%% 跨服时空
%%% @end
%%% Created : 27. 十月 2017 9:52
%%%-------------------------------------------------------------------
-module(group_control_rpc).


%% API
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("group_control.hrl").
-include("log.hrl").



%% %% 查看跨服时空的信息
%% handle(22100, _, Role) ->
%%     {GroupId, Step, ServerInfo} = group_control_mgr:query_group_control_info(),
%%     Rewards = get_group_control_reward(Role, GroupId),
%%     {reply, {Step, ServerInfo, Rewards}};
%% 
%% %% 领取跨服阶段的奖励
%% handle(22101, {Step}, Role) ->
%%     GroupId = sys_env:get(group_id),
%%     Rewards = get_group_control_reward(Role, GroupId),
%%     case lists:keyfind(Step, 1, Rewards) of
%%         false ->
%%             {reply, {?false, ?T("不能领取奖励"), Step}};
%%         {Step, ?GROUP_CONTROL_NO_REWARD} ->
%%             {reply, {?false, ?T("不能领取该阶段的奖励"), Step}};
%%         {Step, ?GROUP_CONTROL_REWARD_RECEIVED} ->
%%             {reply, {?false, ?T("该阶段的奖励已经领取"), Step}};
%%         {Step, ?GROUP_CONTROL_REWARD_NOT_RECEIVED} ->
%%             NewRole = do_receive(Role, GroupId, Step),
%%             {sync, {?true, <<>>, Step}, NewRole}
%%     end;

%% 获取动态分组信息
handle(22150, {}, _Role) ->
    cluster_dynamic_group:push(),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.


%%%%%%%%%%%%%%%%%%%%

%% 达到第二阶段的时候就可以领第一阶段的奖励
get_group_control_reward(Role, GroupId) ->
    {CurrentStep, CurrentVal} = group_control_mgr:get_current_step_and_val(),
    case CurrentStep of
        0 -> [];
        _ ->
            MaxStep = group_control_data:get_constant(max_level),
            Fun = fun(S) ->
                case has_reward(S, CurrentStep, CurrentVal) of
                    true ->
                        {S, var:get_var(Role, acc, {GroupId, S}, ?GROUP_CONTROL_REWARD_NOT_RECEIVED)};
                    false ->
                        {S, ?GROUP_CONTROL_NO_REWARD}
                end
            end,
            lists:map(Fun, lists:seq(1, MaxStep - 1))
    end.

has_reward(Step, CurrentStep, _CurrentVal) when Step > CurrentStep -> false;
has_reward(Step, CurrentStep, _CurrentVal) when Step < CurrentStep -> true;
has_reward(_Step, CurrentStep, CurrentVal) ->
    #group_control_data{need_value = NeedVal} = group_control_data:get_group_control_data(CurrentStep),
    CurrentVal >= NeedVal.

%% 领取跨服阶段奖励
do_receive(Role, GroupId, Step) ->
    #group_control_data{step_reward = StepReward} = group_control_data:get_group_control_data(Step),
    Gain = format:val_to_gain(StepReward, group_control),
    case role_gain:do_notice(Role, Gain) of
        {ok, Role1} ->
            log:log_gain(Gain, Role, Role1, ?log_group_control, util:fbin("跨服时空阶段奖励: ~w", [Step])),
            NewRole = var:set_var(Role1, acc, {GroupId, Step}, ?GROUP_CONTROL_REWARD_RECEIVED),
            NewRole;
        _ ->
            ?ERR("角色Id:~w, 名字:~w, 损益操作失败", [Role#role.id, Role#role.name]),
            Role
    end.
    
