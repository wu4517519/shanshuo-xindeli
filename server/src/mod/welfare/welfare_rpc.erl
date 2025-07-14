%%----------------------------------------------------
%%  
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(welfare_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 限时招募信息
handle(25100, _Data, Role) ->
    welfare:get_info(Role),
    ok;

%% 限时招募领取奖励
handle(25101, {Id}, Role) ->
    case welfare:get_award(Role, Id) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
