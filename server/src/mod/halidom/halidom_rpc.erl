%%----------------------------------------------------
%%  圣物RPC
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(halidom_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 圣物信息
handle(22200, {}, Role) ->
    halidom:push(Role),
    ok;

%% 激活处理
handle(22202, {Id, List}, Role) ->
    case halidom:active(Role, Id, List) of 
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole}
    end;

%% 升级处理
handle(22203, {Id}, Role) ->
    case halidom:uplev(Role, Id) of 
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole}
    end;

%% 进阶处理
handle(22204, {Id, List1, List2}, Role) ->
    case halidom:up_step(Role, Id, List1, List2) of 
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
