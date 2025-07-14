%%----------------------------------------------------
%%  基金
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(month_fund_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 当前开启的基金
handle(24700, {}, Role) ->
    month_fund:push_open_fund(Role),
    ok;

%% 基金详情
handle(24701, {FundId}, Role) ->
    month_fund:push_fund_status(Role, FundId),
    ok;

%% 领取基金
handle(24702, {Id}, Role) ->
    case month_fund:get_reward(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 基金红点
handle(24703, {Id}, Role) ->
    case month_fund:push_red_point(Role, Id) of
        ok ->
            ok;
        {ok, NRole} ->
            {ok, NRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
