%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 充值
%%% @end
%%% Created : 25 Jul 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(charge_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("charge.hrl").

%% 首充礼包信息
handle(21000, {}, Role = #role{m_charge = #m_charge{}}) ->
    charge_misc:push_first_gift(Role),
    ok;

%% 领取首充礼包
handle(21001, {Id}, Role) ->
    case charge_misc:take_first_gift(Role, Id) of
        {ok, Msg, NewRole} ->
            {reply, {?true, Msg}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 三倍返利信息
handle(21005, {}, Role) ->
    {reply, charge_misc:info_triple_rebate(Role)};

%% 每日礼包信息
handle(21006, {}, Role) ->
    charge_misc:push_day_gift(Role),
    ok;

%% 循环礼包信息
handle(21007, {GiftType}, Role) ->
    charge_misc:push_loop_gift(Role, GiftType),
    ok;

%% 每日奖励
handle(21008, {}, Role) ->
    charge_misc:push_day_gift_ext(Role),
    ok;

%% 每日奖励信息
handle(21009, {}, Role) ->
    case charge_misc:get_day_gift_ext(Role) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 每日首充奖励情况
handle(21010, {}, Role) ->
    charge_misc:push_day_first_charge(Role),
    ok;

%% 领取每日首充奖励情况
handle(21011, {}, Role) ->
    case charge_misc:get_day_first_charge(Role) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 首充礼包信息
handle(21012, {}, Role = #role{m_charge = #m_charge{}}) ->
    charge_misc:push_first_gift(Role),
    ok;

%% 领取首充礼包
handle(21013, {Id}, Role) ->
    case charge_misc:take_first_gift(Role, Id) of
        {ok, Msg, NewRole} ->
            {reply, {?true, Msg}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 选择自选英雄
handle(21014, {Id}, Role) ->
    case charge_misc:choose_first_gift(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 检查是否能充值
handle(21016, {ChargeId}, Role) ->
    case charge_misc:check_charge(Role, ChargeId) of
        true ->
            {reply, {ChargeId, ?true}};
        _ ->
            {reply, {ChargeId, ?false}}
    end;

%% 是否能显示周循环礼包
handle(21021, {}, Role) ->
    charge_misc:is_show_week_gift(Role),
    ok;

%% 礼包商店开启的商城id
handle(21022, {}, Role) ->
    List = charge_mall:charge_mall_id_list(Role),
    {reply, {List}};

%% 周月循环0元礼包购买
handle(21023, {PackageId}, Role) ->
    case charge_misc:fire_loop_gift_zero(Role, PackageId) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 商业区红点
handle(21024, {}, Role) ->
    charge_mall:push_point(Role),
    ok;

%% 首充礼包信息
handle(21030, {}, Role = #role{m_charge = #m_charge{}}) ->
    charge_misc:push_first_gift(Role),
    ok;

%% 领取首充礼包
handle(21031, {Id}, Role) ->
    case charge_misc:take_first_gift(Role, Id) of
        {ok, Msg, NewRole} ->
            {reply, {?true, Msg}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 首充礼包信息
handle(21032, {}, Role = #role{m_charge = #m_charge{}}) ->
    charge_misc:push_first_gift(Role),
    ok;

%% 领取首充礼包
handle(21033, {Id}, Role) ->
    case charge_misc:take_first_gift(Role, Id) of
        {ok, Msg, NewRole} ->
            {reply, {?true, Msg}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
