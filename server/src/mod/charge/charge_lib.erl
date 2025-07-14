%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 充值通用方法
%%% @end
%%% Created : 31 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(charge_lib).

%% API
-export([
        data_mod/0
        ,currency_to_gold/2
        ,is_daily_charge/1
        ,to_gold/2
        ,to_gold/3
        ,calc_charge/3
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("charge.hrl").
-include("var.hrl").
-include("trigger.hrl").
-include("gain.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 获取充值数据模块
-spec data_mod() -> charge_data.
data_mod() -> charge_data.

%% @doc 根据货币类型转换成钻石
-spec currency_to_gold(bitstring(), float()) -> integer().
currency_to_gold(_, Amount) -> round(Amount * 10).

%% @doc 今日是否充值
-spec is_daily_charge(#role{}) -> boolean().
is_daily_charge(Role) ->
    var:get_var(Role, day, ?var_day_charge, 0) > 0.

%% @doc 直接转换成相关钻石
-spec to_gold(#role{}, map()) -> {ok, #role{}, map()}.
to_gold(Role, Opt) -> to_gold(Role, Opt, #{}).

-spec to_gold(#role{}, map(), map()) -> {ok, #role{}, map()}.
to_gold(Role, Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}, Args) ->
    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
    Gains = [#gain{label = gold, val = Gold}, #gain{label = gold_acc, val = Gold}],
    case role_gain:do(Role, Gains) of
        {ok, NRole} ->
            Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
            role_trigger:async_fire(NRole, Evts),
            NewRole = NRole,
            case maps:get(msg, Args, <<>>) of
                <<>> when Gold > 0 ->
                    notice:alert(NewRole, color:msg(?T("充值成功，获得~ts~ts"), [{green, Gold}, {assets, gold}]));
                <<>> -> skip;
                Msg -> notice:alert(NewRole, Msg)
            end,
            ?INFO("[~ts]转换成相关钻石[Sn:~s][Packageid:~w][Money:~f][Gold:~w][Args:~w]", [Role#role.name, Sn, PackageId, Money, Gold, Args]),
            {ok, NewRole, Opt};
        _ ->
            ?ERR("角色Id:~w, 名字:~w, 损益操作失败", [Role#role.id, Role#role.name]),
            {ok, Role, Opt}
    end.

%% @doc 角色充值统计
calc_charge({Rid, SrvId}, StartTime, EndTime) ->
    case db:get_one("select sum(money) from mod_charge where rid=? and srv_id=? and status=1 and ctime > ? and ctime < ?", [Rid, SrvId, StartTime, EndTime]) of 
        {ok, Num} when is_float(Num) -> round(Num);
        _Err -> 0
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================
