%%----------------------------------------------------
%% 神装常驻运营礼包
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_holy_eqm_rpc).
-export([
    handle/3
]).
-include("common.hrl").
-include("role.hrl").

%% 通关奖励展示
handle(25500, {}, Role = #role{lev = Lev}) ->
    case Lev >= holiday_holy_eqm_data:get_constant(open_lev) of
        true ->
            holiday_holy_eqm:get_info(Role);
        _ ->
            ok
    end,
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.