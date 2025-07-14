%%----------------------------------------------------
%% 地图相关RPC调用
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(map_rpc).
-export([handle/3]).
-include("common.hrl").
-include("role.hrl").
-include("pos.hrl").

%% 操作地图单位
handle(10200, {BattleId, Id, Action}, Role = #role{pos = #pos{map_id = _MapId}}) ->
    ?DEBUG("BattleId:~w, Id:~w, Action:~w",[BattleId, Id, Action]),
    case unit_action:action({BattleId, Id}, Action, Role) of
        {ok, Msg, Time, NewRole = #role{}} ->
            {reply, {?true, Msg, BattleId, Id, Time}, NewRole};
        {ok, Msg, NewRole = #role{}} ->
            {reply, {?true, Msg, BattleId, Id, 0}, NewRole};
        {ok, NewRole} when is_record(NewRole, role) ->
            {reply, {?true, <<>>, BattleId, Id, 0}, NewRole};
        {ok, Msg, Time} when is_integer(Time) ->
            {reply, {?true, Msg, BattleId, Id, Time}};
        {ok, Msg} ->
            {reply, {?true, Msg, BattleId, Id, 0}};
        {ok} -> ok;
        ok -> ok;
        {false, Msg} ->
            {reply, {?false, Msg, BattleId, Id, 0}}
    end;

%% %% 请求进入指定地图
%% handle(10201, {MapId}, Role) ->
%%     case map:role_enter(MapId, Role) of
%%         {error, Rease} ->
%%             notice:alert(Rease),
%%             ok;
%%         {ok, NRole} ->
%%             {reply, {?true}, NRole}
%%     end;

%% 角色移动
handle(10215, _, #role{pos = undefined}) -> %% 未进入地图
    ok;
handle(10215, _, #role{pos = #pos{map_pid = MapPid}}) when not is_pid(MapPid) ->
    ok;
handle(10215, {BaseId, _X, _Y, _Dir}, #role{pos = #pos{map_bid = MapBaseId}}) when BaseId =/= MapBaseId ->
    ok;
handle(10215, _, _Role = #role{status = Status}) when Status =/= ?status_normal ->
    %% 非正常状态，不可移动
    ok;
handle(10215, {_BaseId, X, Y, Dir}, Role) ->
    {ok, map:role_move(X, Y, Dir, Role)};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------
