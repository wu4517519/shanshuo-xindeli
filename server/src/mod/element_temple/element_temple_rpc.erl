%%----------------------------------------------------
%%  元素神殿
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(element_temple_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 通关奖励展示
handle(25000, {}, Role) ->
    element_temple:push_base(Role),
    ok;

%% 挑战元素神殿
handle(25001, {CampType, GuardId, FormationType, PosInfo, HallowsId}, Role) ->
    case element_temple:combat(Role, CampType, GuardId, FormationType, PosInfo, HallowsId) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 扫荡
handle(25002, {CampType, GuardId}, Role) ->
    case element_temple:auto_combat(Role, CampType, GuardId) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 购买挑战次数
handle(25003, {}, Role) ->
    case element_temple:buy_combat_num(Role) of
        {ok, NRole} ->
            {reply, {?true, ?T("购买成功")}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
