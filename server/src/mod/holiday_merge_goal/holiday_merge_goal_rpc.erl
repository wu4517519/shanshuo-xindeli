%%----------------------------------------------------
%%  合服目标
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_merge_goal_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%查询活动信息
handle(27300, {}, Role) ->
    holiday_merge_goal_mgr:push(Role),
    ok;

%% 领取奖励
handle(27301, {IdList}, Role) ->
    role:send_buff_begin(),
    UsortIdList = lists:usort(IdList),
    case holiday_merge_goal_mgr:get_reward(UsortIdList, Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("领取奖励失败")}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
