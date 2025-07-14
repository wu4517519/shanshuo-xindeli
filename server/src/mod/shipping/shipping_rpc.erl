%%----------------------------------------------------
%% 远航悬赏
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(shipping_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("shipping.hrl").

%% 远航信息
handle(23800, {}, Role) ->
    shipping:info(Role),
    ok;

%% 接取订单
handle(23802, {OrderId, PartnerIds}, Role) ->
    case shipping:do_order(Role, OrderId, PartnerIds) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 完成订单
handle(23803, {OrderId, Type}, Role) ->
    role:send_buff_begin(),
    case shipping:finish_order(Role, OrderId, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, OrderId}, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg, OrderId}}
    end;

%% 刷新订单
handle(23804, {}, Role) ->
    case shipping:refresh_orders(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 一键领取
handle(23806, {}, Role) ->
    case shipping:one_finish_order(Role) of
        {ok, NewRole, OrderIdList} ->
            {reply, {?true, <<>>, OrderIdList}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, []}}
    end;

%% 是否开启活动
handle(23805, {}, Role) ->
    {reply, {shipping:is_open_holiday(Role)}};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
