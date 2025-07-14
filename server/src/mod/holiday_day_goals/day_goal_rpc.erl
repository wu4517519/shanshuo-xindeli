%%----------------------------------------------------
% 七日目标
%% @author
%%----------------------------------------------------
-module(day_goal_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 请求七日活动信息
handle(13601, {}, Role) ->
    day_goals:push(Role),
    ok;

%% 请求七日活动领取
handle(13602, {Type, Day, Id, CliId}, Role) ->
    case day_goals:get_award(Role, Type, Id) of
        {false, Msg} ->
            {reply, {?false, Msg, Type, Day, Id, CliId, 0, 0 }};
        {ok, Status, Num, NRole} ->
            {reply, {?true, <<>>, Type, Day, Id, CliId, Status, Num}, NRole}
    end;

%% 请求新七日活动信息
handle(13604, {}, Role) ->
    day_goals_new:push_quest(Role),
    ok;

%% 提交任务
handle(13606, {Id}, Role) ->
    case day_goals_new:commit_quest(Role, Id) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 等级任务展示
handle(13607, {}, Role) ->
    day_goals_new:push_lev_reward(Role),
    ok;

%% 领取等级礼包
handle(13608, {Lev}, Role) ->
    case day_goals_new:take_lev_reward(Role, Lev) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
