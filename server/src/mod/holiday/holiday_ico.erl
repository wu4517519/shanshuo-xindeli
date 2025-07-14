%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 活动图标
%%% @end
%%% Created : 27 Dec 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(holiday_ico).

%% API
-export([
         get_ico/1
         , push_ico/2
         , close/2
         , reset_flush/0
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("activity.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 活动对应的独立图标配置
get_cfg_ico(?hd_3001_func_boss) -> 15;
get_cfg_ico(?hd_3006_func_partner) -> 19;
get_cfg_ico(?hd_1009_charge_back) -> 0;
get_cfg_ico(?hd_91014_charge_sale_star) ->1004;
get_cfg_ico(?hd_991014_charge_sale_star) ->1003;
get_cfg_ico(?hd_991015_charge_sale) ->1001;
get_cfg_ico(?hd_991016_charge_sale) ->1001;
get_cfg_ico(?hd_991017_charge_sale) ->1001;
get_cfg_ico(?hd_991018_charge_sale) ->1001;
get_cfg_ico(?hd_991019_charge_sale) ->1001;
get_cfg_ico(?hd_991020_charge_sale) ->1001;
get_cfg_ico(Bid) ->
    function_data:holiday_ico(Bid).

%% @doc 活动对应的独立图标
%
get_ico(Bid) ->
    get_cfg_ico(Bid).
get_ico(Bid, <<>>) ->
    get_cfg_ico(Bid);
get_ico(Bid, IcoBin) ->
    DataIco = get_cfg_ico(Bid),
    case DataIco > 0 of
        true ->
            case catch binary_to_integer(IcoBin) of
                IcoInt when is_integer(IcoInt) -> IcoInt;
                Err ->
                    ?ERR("活动[Bid:~w]的[ico:~w]配置有误:~w", [Bid, IcoBin, Err]),
                    DataIco
            end;
        false -> 0
    end.

%% @doc 推送独立图标
push_ico(Role, Holiday = #holiday{main_ico = {Ico, Res}, bid = Bid, title = Title}) when Ico > 0 ->
    case check_ico(Role, Holiday) of
        open ->
            activity_self:set_activity(Ico, ?activity_status_start, [Bid], [{?activity_ext_name, Res, Title}]),
            set(Bid, Ico),
            ok;
        close ->
            activity_self:set_activity(Ico, ?activity_status_end, []),
            unset(Bid),
            ok
    end;
push_ico(Role, Holiday = #holiday{ico = IcoBin, bid = Bid}) ->
    Ico = get_ico(Bid, IcoBin),
    ?DEBUG("open===bid=~w icon=~w", [Bid, {IcoBin, Ico}]),
    case Ico > 0 of
        true ->
            case check_ico(Role, Holiday) of
                open ->
                    activity_self:set_activity(Ico, ?activity_status_start, [Bid]),
                    set(Bid, Ico),
                    ok;
                close ->
                    activity_self:set_activity(Ico, ?activity_status_end, []),
                    unset(Bid),
                    ok
            end;
        false -> skip
    end,
    ok;
push_ico(_Role, _Holiday) ->
    ok.

%% @doc 关闭ico
close(_Role, #holiday{ico = IcoBin, bid = Bid}) ->
    Ico = get_ico(Bid, IcoBin),
    case Ico > 0 of
        true ->
            activity_self:set_activity(Ico, ?activity_status_end, []),
            unset(Bid),
            ok;
        false -> skip
    end,
    ok.

%% @doc 重置所有ico并推送
reset_flush() ->
    List = case erase(?MODULE) of
               L = [_ | _] -> L;
               _ -> []
           end,
    [activity_self:set_activity(Ico, ?activity_status_end, []) || {_Bid, Ico} <- List],
    ok.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 检查ico状态
check_ico(Role, Holiday = #holiday{bid = Bid}) ->
    case lists:member(Bid, ?id_list_filter_gain) of
        true ->
            case holiday_rule:is_gain_reward(Role, Holiday) of
                true -> close;
                _ -> open
            end;
        false -> open
    end.

%% @doc 记录ico
set(Bid, Ico) ->
    List = dict_ico(),
    NewList = lists:keystore(Bid, 1, List, {Bid, Ico}),
    erlang:put(?MODULE, NewList).

%% @doc 删除ico记录
unset(Bid) ->
    List = dict_ico(),
    NewList = lists:keydelete(Bid, 1, List),
    erlang:put(?MODULE, NewList).

%% @doc 获取ico记录
dict_ico() ->
    case erlang:get(?MODULE) of
        List = [_ | _] -> List;
        _ -> []
    end.
