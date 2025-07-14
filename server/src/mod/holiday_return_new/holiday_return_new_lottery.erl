%%----------------------------------------------------
%% 新版回归活动 -- 回归抽奖
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_return_new_lottery).
-export([
    push_draw_info/1
    ,lottery/2
    ,draw/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_return_new.hrl").

%% @doc 推送回归抽奖信息
-spec push_draw_info(#role{}) -> ok.
push_draw_info(Role = #role{m_holiday_return_new = #m_holiday_return_new{period = Period, free_draw_count = FreeDrawCount, draw_count = DrawCount, draw_type_info = DarwTypeInfo, start_time = StartTime, end_time = EndTime}}) ->
    case holiday_return_new:check_open(Role) of
        {ok, Period} ->
            FreeFlag = util:if_true(FreeDrawCount >= holiday_return_new_data:get_const(free_draw_time), ?false, ?true),
            AllList = holiday_return_new_data:get_award_list(Period),
            Fun = fun({Type, Count}, Acc) ->
                TypeList = [Show | _] = holiday_return_new_data:get_type_award_info({Period, Type}),
                [{Type, Count, length(TypeList), Show} | Acc]
                end,
            CliInfo = lists:foldl(Fun, [], DarwTypeInfo),
            sys_conn:pack_send(27903, {EndTime, StartTime, DrawCount, length(AllList), FreeFlag, CliInfo}),
            ok;
        _ ->
            ok
    end.

%% @doc 回归抽奖
-spec lottery(#role{}, integer()) -> {ok, #role{}} | {false, binary()}.
lottery(Role = #role{m_holiday_return_new = #m_holiday_return_new{period = Period, draw_count = DrawCount}}, CostType) ->
    case holiday_return_new:check_open(Role) of
        {ok, Period} ->
            AllList = holiday_return_new_data:get_award_list(Period),
            Times = case CostType of
                        ?holiday_return_new_draw_free ->
                            1;
                        ?holiday_return_new_draw_one ->
                            1;
                        _ ->
                            10
                    end,
            NewDrawCount = DrawCount + Times,
            case NewDrawCount > length(AllList) of
                false ->
                    draw(Role, CostType);
                _ ->
                    {false, ?T("抽奖次数已达上限")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

draw(Role = #role{m_holiday_return_new = #m_holiday_return_new{free_draw_count = FreeCount}}, CostType = ?holiday_return_new_draw_free) ->
    case FreeCount < holiday_return_new_data:get_const(free_draw_time) of
        true ->
            draw_process(Role, 1, CostType, []);
        _ ->
            {false, ?T("免费次数已用完")}
    end;
draw(Role, CostType) when CostType =:= ?holiday_return_new_draw_one orelse CostType =:= ?holiday_return_new_draw_ten ->
    Times = util:if_true(CostType =:= ?holiday_return_new_draw_one, 1, 10),
    Expend = cal_draw_expend(Role, Times),
    draw_process(Role, Times, CostType, Expend);
draw(_Role, _) ->
    {false, ?T("抽奖失败")}.

draw_process(Role, Times, CostType, Expend) ->
    {NRole, Award} = do_draw(Role, Times, []),
    Gain = format:val_to_gain(Award, holiday_return_new_lottery_gain),
    Loss = format:val_to_loss(Expend, holiday_return_new_lottery_loss),
    case role_gain:do_notice(NRole, Gain ++ Loss) of
        {ok, NRole1 = #role{m_holiday_return_new = MHolidayReturnNew = #m_holiday_return_new{free_draw_count = FreeDrawCount}}} ->
            log:log_gain(Gain ++ Loss, NRole, NRole1, ?LS("新版回归活动_回归抽奖"), util:fbin(?T("次数:~w，类型：~w"), [Times, CostType])),
            NewRole = case CostType =:= ?holiday_return_new_draw_free of
                          true ->
                              NRole2 = NRole1#role{m_holiday_return_new = MHolidayReturnNew#m_holiday_return_new{free_draw_count = FreeDrawCount + 1}},
                              NRole2;
                          _ ->
                              NRole1
                      end,
            push_draw_info(NewRole),
            {ok, NewRole};
        _ ->
            {false, ?T("抽奖失败")}
    end.

do_draw(Role, 0, Award) ->
    {Role, Award};
do_draw(Role, Time, Award) ->
    {NRole, AwardOne} = get_one_award(Role),
    do_draw(NRole, Time - 1, AwardOne ++ Award).

get_one_award(Role = #role{m_holiday_return_new = MHolidayReturnNew = #m_holiday_return_new{period = Period, draw_count = DrawCount, draw_info = DrawInfo, draw_type_info = DrawTypeInfo}}) ->
    AllAwardList = holiday_return_new_data:get_award_list(Period),
    Fun1 = fun(Id, Acc) ->
        case lists:keyfind(Id, 1, Acc) of
            A when is_tuple(A)->
                Acc -- [A];
            _ ->
                Acc
        end
    end,
    AllAwardList1 = lists:foldl(Fun1, AllAwardList, DrawInfo),       %% 筛除已买过的
    Fun2 = fun(Award = {_, _, _, _, Must, _, _}, Acc) ->
        case Must > 0 andalso (DrawCount + 1) =:= Must of
            true ->
                [Award | Acc];
            _ ->
                Acc
        end
    end,
    AllAwardList2 = lists:foldl(Fun2, [], AllAwardList1),       %% 筛出必出的
    {Id, TypeId, Reward, _, _, _, _} =
        case AllAwardList2 of
            [_ | _] ->      %% 如果有必出的就直接从必出列表中取
                util:rand_list(AllAwardList2, 6);
            _ ->
                Fun3 = fun(A = {_, _, _, MustNot, _, _, _}, Acc) ->
                    case MustNot > 0 andalso (DrawCount + 1) =< MustNot of
                        true ->
                            Acc;
                        _ ->
                            [A | Acc]
                    end
                       end,
                AllAwardList3 = lists:foldl(Fun3, [], AllAwardList1),       %% 筛除N次前必不出的
                util:rand_list(AllAwardList3, 6)
        end,
    Num = list_util:keyfind(TypeId, DrawTypeInfo, 0),
    NewDrawTypeInfo = lists:keystore(TypeId, 1, DrawTypeInfo, {TypeId, Num + 1}),
    NewMHolidayReturnNew = MHolidayReturnNew#m_holiday_return_new{draw_count = DrawCount + 1, draw_info = [Id | DrawInfo], draw_type_info = NewDrawTypeInfo},
    NRole = Role#role{m_holiday_return_new = NewMHolidayReturnNew},
    {NRole, Reward}.

%% 计算抽奖消耗
cal_draw_expend(Role, Times) ->
    [{ItemId, ItemNum}] = holiday_return_new_data:get_const(draw_item_cost),
    {_, HasNum} = package:count(by_base_id, ItemId, Role#role.p_bag),
    [{ValId, Val}] = holiday_return_new_data:get_const(draw_item_value),
    case HasNum >= ItemNum * Times of
        true ->
            [{ItemId, ItemNum * Times}];
        _ ->
            Num = (ItemNum * Times - HasNum) * Val,
            [{ItemId, HasNum}, {ValId, Num}]
    end.




















