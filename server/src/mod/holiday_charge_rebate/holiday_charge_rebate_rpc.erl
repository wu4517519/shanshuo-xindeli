%%----------------------------------------------------
%%  元旦充值返利
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_charge_rebate_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 基础信息
handle(28100, {}, Role) ->
    holiday_charge_rebate:push_base_info(Role),
    ok;

%% 点击日志上报(活动期间只上报一次)
handle(28101, {}, Role) ->
    case holiday_charge_rebate:click_log(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 请求红点
handle(28102, {}, Role) ->
    holiday_charge_rebate:push_point(Role),
    ok;

%% 点击图标
handle(28103, {}, Role) ->
    case holiday_charge_rebate:click_ico(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
