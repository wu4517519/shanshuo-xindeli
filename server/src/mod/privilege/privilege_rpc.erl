%%----------------------------------------------------
%%  特权
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(privilege_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 特权激活情况
handle(24500, {}, Role) ->
    privilege:push(Role),
    ok;

%% 购买特权
handle(24501, {Id}, Role) ->
    case privilege:buy(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 特权礼包情况
handle(24502, {}, Role) ->
    privilege:push_gift(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
