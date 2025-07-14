%%----------------------------------------------------
%% 多轮自选不放回抽奖
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_optional_lottery).
-export([
    init/0
    ,push_point/1
    ,zero_flush/1
    ,click_ico/1
    ,push_base_info/1
    ,push_award_info/1
    ,get_optional_list/1
    ,choose_option/2
    ,next_round/1
    ,lottery/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_optional_lottery.hrl").
-include("var.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_optional_lottery{}.
init() -> #m_holiday_optional_lottery{}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_optional_lottery = MH = #m_holiday_optional_lottery{camp_id = CampId}}) ->
    NewRole =
        case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
            #holiday{camp_id = CampId} ->
                push_point(Role),
                Role;
            #holiday{camp_id = NewCampId} ->
                NRole1 = add_log(Role),
                NRole2 = NRole1#role{m_holiday_optional_lottery = MH#m_holiday_optional_lottery{camp_id = NewCampId, round = 1,
                    optional_type_id_list = [], optional_type_info = [], round_draw_count = [], draw_count = 0, draw_info = [], draw_type_info = [], ext = []}},
                NRole3 = var:set_var(NRole2, other, ?var_other_optional_lottery, ?true),
                push_base_info(NRole3),
                push_point(NRole3),
                NRole3;
            _ ->
                NRole1 = add_log(Role),
                NRole1
        end,
    {ok, NewRole}.

%% 日志上报
add_log(Role = #role{m_holiday_optional_lottery = #m_holiday_optional_lottery{round_draw_count = RoundDrawCount}}) ->
    Val = var:get_var(Role, other, ?var_other_optional_lottery, ?false),
    case Val =:= ?true of
        true ->
            log:save(optional_lottery_info, {Role, util:fbin(?LS("每轮抽奖情况：~w"), [RoundDrawCount])}),
            NRole1 = var:set_var(Role, other, ?var_other_optional_lottery, ?false),
            NRole1;
        _ ->
            Role
    end.

%% @doc 请求红点
-spec push_point(#role{}) -> ok.
push_point(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
        #holiday{} ->
            case var:get_var(Role, day, ?var_day_optional_lottery_point, ?false) of   %% 活动期间每天首次登录有红点
                ?false ->
                    sys_conn:pack_send(28306, {?true, <<>>});
                _ ->
                    sys_conn:pack_send(28306, {?false, <<>>})
            end;
        _ ->
            sys_conn:pack_send(28306, {?false, ?T("活动未开启")})
    end.

%% @doc 点击图标
-spec click_ico(#role{}) -> {ok, #role{}} | {false, binary()}.
click_ico(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
        #holiday{} ->
            case var:get_var(Role, day, ?var_day_optional_lottery_point, ?false) of   %% 活动期间首次登录有红点
                ?false ->
                    NRole1 = var:set_var(Role, day, ?var_day_optional_lottery_point, ?true),
                    push_point(NRole1),
                    {ok, NRole1};
                _ ->
                    {false, ?T("红点已消失")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 抽奖基础信息
-spec push_base_info(#role{}) -> ok.
push_base_info(Role = #role{m_holiday_optional_lottery = #m_holiday_optional_lottery{round = Round, round_draw_count = RoundDrawCountList,
    draw_info = DrawInfo, optional_type_id_list = OptionalTypeList}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
        #holiday{start_time = StartTime, end_time = EndTime} ->
            DayCount = var:get_var(Role, day, ?var_day_optional_lottery_time, 0),
            DayGoldCount = holiday_optional_lottery_data:get_const(day_draw_time),
            DayTime = DayGoldCount - DayCount,
            DayOriginalCount = var:get_var(Role, day, ?var_day_optional_lottery_original_time, 0),
            DayOriginalGoldCount = holiday_optional_lottery_data:get_const(day_original_draw_time),
            DayOriginalTime = DayOriginalGoldCount - DayOriginalCount,
            CliInfo = list_util:keyfind(Round, DrawInfo, []),
            RoundDrawCount = list_util:keyfind(Round, RoundDrawCountList, 0),
            OptionalTypeId = list_util:keyfind(Round, OptionalTypeList, 0),
            MaxRound = holiday_optional_lottery_data:get_const(max_round),
            NextRound = util:if_true(lists:keymember(OptionalTypeId, 1, CliInfo) andalso (Round + 1) =< MaxRound, ?true, ?false),
            sys_conn:pack_send(28300, {EndTime, StartTime, Round, RoundDrawCount, OptionalTypeId, DayTime, NextRound, CliInfo, DayOriginalTime}),
            ok;
        _ ->
            ok
    end.

%% @doc 奖励信息
-spec push_award_info(#role{}) -> ok.
push_award_info(Role = #role{m_holiday_optional_lottery = #m_holiday_optional_lottery{round = Round, draw_type_info = DrawTypeInfo}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
        #holiday{} ->
            CliInfo = list_util:keyfind(Round, DrawTypeInfo, []),
            sys_conn:pack_send(28301, {CliInfo}),
            ok;
        _ ->
            ok
    end.

%% @doc 请求终极奖励可选列表
-spec get_optional_list(#role{}) -> {ok, #role{}} | {false, binary()}.
get_optional_list(Role = #role{m_holiday_optional_lottery = #m_holiday_optional_lottery{round = Round, draw_type_info = DrawTypeInfo,
    optional_type_id_list = OptionalTypeList, optional_type_info = OptionalTypeInfo}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
        #holiday{camp_id = CampId} ->
            RoundDrawTypeInfo = list_util:keyfind(Round, DrawTypeInfo, []),
            OptionalTypeId = list_util:keyfind(Round, OptionalTypeList, 0),
            case lists:keymember(OptionalTypeId, 1, RoundDrawTypeInfo) of
                false ->
                    OptionalList = holiday_optional_lottery_data:get_optional_list(CampId),
                    Fun = fun({TypeId, LimitCount, _, _, _, _, LimitRound}, Acc) ->
                        Count = list_util:keyfind(TypeId, OptionalTypeInfo, 0),
                        [{TypeId, Count, LimitCount, LimitRound} | Acc]
                          end,
                    CliInfo = lists:foldl(Fun, [], OptionalList),
                    {ok, CliInfo};
                _ ->
                    {false, ?T("您已获得本轮终极大奖")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 选择终极奖励
-spec choose_option(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
choose_option(Role = #role{m_holiday_optional_lottery = MH = #m_holiday_optional_lottery{round = Round, optional_type_id_list = OptionalTypeList,
    optional_type_info = OptionalTypeInfo, draw_info = DrawInfo}}, ChooseTypeId) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
        #holiday{camp_id = CampId} ->
            NowOption = list_util:keyfind(Round, OptionalTypeList, 0),
            RoundDrawInfo = list_util:keyfind(Round, DrawInfo, []),
            case lists:keymember(NowOption, 1, RoundDrawInfo) of
                false ->
                    case holiday_optional_lottery_data:get_optional_info({CampId, ChooseTypeId}) of
                        {LimitCount, _, _ , _, _, LimitRound} ->
                            Count = list_util:keyfind(ChooseTypeId, OptionalTypeInfo, 0),
                            case LimitRound =< Round of
                                true when (LimitCount - Count) > 0 ->
                                    NewOptionalTypeList = lists:keystore(Round, 1, OptionalTypeList, {Round, ChooseTypeId}),
                                    NRole = Role#role{m_holiday_optional_lottery = MH#m_holiday_optional_lottery{optional_type_id_list = NewOptionalTypeList}},
                                    push_base_info(NRole),
                                    {ok, NRole};
                                _ ->
                                    {false, ?T("不可选择该奖励")}
                            end;
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                _ ->
                    {false, ?T("本轮自选奖励已抽中")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 跳转到下一轮
-spec next_round(#role{}) -> {ok, #role{}} | {false, binary()}.
next_round(Role = #role{m_holiday_optional_lottery = MH = #m_holiday_optional_lottery{round = Round, round_draw_count = RoundDrawCountList,
    optional_type_id_list = OptionalTypeIdList, draw_info = DrawInfo}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
        #holiday{camp_id = CampId} ->
            MaxRound = holiday_optional_lottery_data:get_const(max_round),
            case (Round + 1) =< MaxRound of
                true ->
                    AllList = holiday_optional_lottery_data:get_award_list({CampId, Round}),
                    RoundDrawCount = list_util:keyfind(Round, RoundDrawCountList, 0),
                    OptionalTypeId = list_util:keyfind(Round, OptionalTypeIdList, 0),
                    IdPosList = list_util:keyfind(Round, DrawInfo, []),
                    case RoundDrawCount >= (length(AllList) + 1) orelse lists:keymember(OptionalTypeId, 1, IdPosList) =:= true of
                        true ->
                            NRole = Role#role{m_holiday_optional_lottery = MH#m_holiday_optional_lottery{round = min(MaxRound, Round + 1)}},
                            push_base_info(NRole),
                            {ok, NRole};
                        _ ->
                            {false, ?T("未满足进入下一轮的条件")}
                    end;
                _ ->
                    {false, ?T("当前已是最大轮次")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 抽奖
-spec lottery(#role{}, integer()) -> {ok, #role{}} | {false, binary()}.
lottery(Role = #role{m_holiday_optional_lottery = #m_holiday_optional_lottery{round = Round, round_draw_count = RoundDrawCountList,
    optional_type_id_list = OptionalTypeIdList, draw_info = DrawInfo}}, Pos) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3045_func_optional_lottery, ?hd_93045_func_optional_lottery, ?hd_993045_func_optional_lottery]) of
        #holiday{camp_id = CampId} ->
            AllList = holiday_optional_lottery_data:get_award_list({CampId, Round}),
            NewDrawCount = list_util:keyfind(Round, RoundDrawCountList, 0) + 1,
            IdPosList = list_util:keyfind(Round, DrawInfo, []),
            case lists:keymember(Pos, 2, IdPosList) of
                false ->
                    case NewDrawCount > (length(AllList) + 1) of
                        false ->
                            OptionalTypeId = list_util:keyfind(Round, OptionalTypeIdList, 0),
                            case OptionalTypeId =/= 0 of
                                true ->
                                    {Expend, CostType} = cal_draw_expend(Role),
                                    DayCount = var:get_var(Role, day, ?var_day_optional_lottery_time, 0),
                                    DayGoldCount = holiday_optional_lottery_data:get_const(day_draw_time),
                                    DayOriginalCount = var:get_var(Role, day, ?var_day_optional_lottery_original_time, 0),
                                    DayOriginalGoldCount = holiday_optional_lottery_data:get_const(day_original_draw_time),
                                    case CostType =:= ?holiday_optional_lottery_one orelse DayCount < DayGoldCount orelse DayOriginalCount< DayOriginalGoldCount of
                                        true  ->
                                            draw_process(Role, CampId, CostType, Expend, Pos);
                                        _ ->
                                            {false, ?T("今日钻石兑换次数已达上限")}
                                    end;
                                _ ->
                                    {false, ?T("请先选择终极大奖")}
                            end;
                        _ ->
                            {false, ?T("您已获得全部奖励")}
                    end;
                _ ->
                    {false, ?T("该位置已经抽过了哦")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

draw_process(Role, CampId, CostType, Expend, Pos) ->
    {NRole, Award} = do_draw(Role, Pos),
    Gain = format:val_to_gain(Award, holiday_optional_lottery_gain),
    Loss = format:val_to_loss(Expend, holiday_optional_lottery_loss),
    case role_gain:do_notice(NRole, Gain ++ Loss) of
        {ok, NRole1 = #role{m_holiday_optional_lottery = MH = #m_holiday_optional_lottery{round = Round, round_draw_count = RoundDrawCountList}}} ->
            RoundDrawCount = list_util:keyfind(Round, RoundDrawCountList, 0),
            log:log_gain(Gain ++ Loss, NRole, NRole1, ?LS("多轮自选不放回抽奖"), util:fbin(?LS("轮次：~w，次数：~w，类型：~w，奖励：~w"), [Round, RoundDrawCount, CostType, Award])),
            
            NewRole = case CostType of
                          ?holiday_optional_lottery_gold ->
                              DayCount = var:get_var(NRole1, day, ?var_day_optional_lottery_time, 0),
                              NRole2 = var:set_var(NRole1, day, ?var_day_optional_lottery_time, DayCount + 1),
                              NRole2;
                          ?holiday_optional_lottery_original_gold ->
                              DayOriginalCount = var:get_var(NRole1, day, ?var_day_optional_lottery_original_time, 0),
                              NRole3 = var:set_var(NRole1, day, ?var_day_optional_lottery_original_time, DayOriginalCount + 1),
                              NRole3;
                          _ ->
                              NRole1
                      end,
            AllList = holiday_optional_lottery_data:get_award_list({CampId, Round}),
            NewRole1 = case RoundDrawCount >= (length(AllList) + 1) of
                           true ->     %% 本轮奖励都抽完，自动进入下一轮
                               MaxRound = holiday_optional_lottery_data:get_const(max_round),
                               NewRole#role{m_holiday_optional_lottery = MH#m_holiday_optional_lottery{round = min(MaxRound, Round + 1)}};
                           _ ->
                               NewRole
                       end,
            push_base_info(NewRole1),
            {ok, NewRole1};
        _ ->
            {false, ?T("抽奖失败")}
    end.

do_draw(Role = #role{m_holiday_optional_lottery = MH = #m_holiday_optional_lottery{camp_id = CampId, round = Round,
    optional_type_id_list = OptionalTypeIdList, draw_info = DrawInfo, round_draw_count = RoundDrawCountList, draw_type_info = DrawTypeInfoList,
    optional_type_info = OptionalTypeInfo, draw_count = DrawCount}}, Pos) ->
    AllAward = holiday_optional_lottery_data:get_award_list({CampId, Round}),
    OptionalTypeId = list_util:keyfind(Round, OptionalTypeIdList, 0),
    {_, ORewards, OMustNot, Omust, OPro, _} = holiday_optional_lottery_data:get_optional_info({CampId, OptionalTypeId}),
    AllAwardList = AllAward ++ [{OptionalTypeId, OptionalTypeId, ORewards, OMustNot, Omust, OPro}],
    Fun1 = fun({Id, _}, Acc) ->
        case lists:keyfind(Id, 1, Acc) of
            A when is_tuple(A)->
                Acc -- [A];
            _ ->
                Acc
        end
    end,
    RoundDrawInfo = list_util:keyfind(Round, DrawInfo, []),
    AllAwardList1 = lists:foldl(Fun1, AllAwardList, RoundDrawInfo),       %% 筛除已买过的
    RoundDrawCount = list_util:keyfind(Round, RoundDrawCountList, 0),
    Fun2 = fun(Award = {_, _, _, _, Must, _}, Acc) ->
        case Must > 0 andalso (RoundDrawCount + 1) =:= Must of
            true ->
                [Award | Acc];
            _ ->
                Acc
        end
    end,
    AllAwardList2 = lists:foldl(Fun2, [], AllAwardList1),       %% 筛出必出的
    {Id, TypeId, Reward, _, _, _} =
        case AllAwardList2 of
            [_ | _] ->      %% 如果有必出的就直接从必出列表中取
                util:rand_list(AllAwardList2, 6);
            _ ->
                Fun3 = fun(A = {_, _, _, MustNot, _, _}, Acc) ->
                    case MustNot > 0 andalso (RoundDrawCount + 1) =< MustNot of
                        true ->
                            Acc;
                        _ ->
                            [A | Acc]
                    end
                end,
                AllAwardList3 = lists:foldl(Fun3, [], AllAwardList1),       %% 筛除N次前必不出的
                util:rand_list(AllAwardList3, 6)
        end,
    RoundDrawTypeInfo = list_util:keyfind(Round, DrawTypeInfoList, []),
    NewRoundDrawTypeInfo = lists:keystore(TypeId, 1, RoundDrawTypeInfo, {TypeId, list_util:keyfind(TypeId, RoundDrawTypeInfo, 0) + 1}),
    NewDrawTypeInfoList = lists:keystore(Round, 1, DrawTypeInfoList, {Round, NewRoundDrawTypeInfo}),
    
    NewRoundDrawInfo = lists:keystore(Id, 1, RoundDrawInfo, {Id, Pos}),
    NewDrawInfo = lists:keystore(Round, 1, DrawInfo, {Round, NewRoundDrawInfo}),
    
    NewRoundDrawCountList = lists:keystore(Round, 1, RoundDrawCountList, {Round, RoundDrawCount + 1}),
    
    NewOptionalTypeInfo = case Id > 10000 of        %%自选奖励id从10000开始
                              true ->
                                  OptionCount = list_util:keyfind(Id, OptionalTypeInfo, 0),
                                  lists:keystore(Id, 1, OptionalTypeInfo, {Id, OptionCount + 1});
                              _ ->
                                  OptionalTypeInfo
                          end,
    
    NewMH = MH#m_holiday_optional_lottery{optional_type_info = NewOptionalTypeInfo, round_draw_count = NewRoundDrawCountList,
        draw_count = DrawCount + 1, draw_info = NewDrawInfo, draw_type_info = NewDrawTypeInfoList},
    NRole = Role#role{m_holiday_optional_lottery = NewMH},
    {NRole, Reward}.

%% 计算抽奖消耗
cal_draw_expend(Role) ->
    [{ItemId, ItemNum}] = holiday_optional_lottery_data:get_const(draw_expend),
    {_, HasNum} = package:count(by_base_id, ItemId, Role#role.p_bag),
    case HasNum >= ItemNum of
        true ->
            {[{ItemId, ItemNum}], ?holiday_optional_lottery_one};
        _ ->
            DayCount = var:get_var(Role, day, ?var_day_optional_lottery_time, 0),
            DayGoldCount = holiday_optional_lottery_data:get_const(day_draw_time),
            case DayCount >= DayGoldCount of
                false ->
                    [{ValId, Val}] = holiday_optional_lottery_data:get_const(draw_expend_value),
                    {[{ValId, Val}], ?holiday_optional_lottery_gold};
                _ ->
                    [{ValId, Val}] = holiday_optional_lottery_data:get_const(draw_original_price),
                    {[{ValId, Val}], ?holiday_optional_lottery_original_gold}
            end
    end.




















