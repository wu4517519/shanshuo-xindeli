%%----------------------------------------------------
% 活动处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday).
-export([
    type_all/2
    ,holiday_one/2
    ,point/2
    ,point2/2
    ,take/4
    ,can_get_reward/2
    ,push_bid_can_reward/2
    ,push_bid_can_reward/3
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("activity.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("holiday_lanterm.hrl").
-include("quest.hrl").
-include("dial.hrl").
-include("holiday_accumulate.hrl").
-include("holiday_boss_new.hrl").
-include("holiday_boss.hrl").
-include("holiday_predict.hrl").
-include("holiday_term_begins.hrl").
-include("holiday_petard.hrl").
-include("holiday_merge_goal.hrl").
-include("holiday_fire_gift.hrl").
-include("holiday_valentines.hrl").
-include("holiday_new_week_card.hrl").
-include("holiday_practise_tower.hrl").

%% @doc 获取指定类型所有活动(第一次打开请求
-spec type_all(#role{}, all | 0..2) -> tuple().
type_all(Role = #role{account = Account}, Type) ->
    HolidayList = holiday_lib:list_type_holiday(Role, Type),
    Now = date:unixtime(),
    MaxDunId = dungeon_heaven_lib:get_max_dun_id(Role),
    IsWhite = ip_mgr:is_white_acc(Account),
    F = fun(#holiday{tbid = ?hd_1031_charge_holy_eqm}, XSum) when MaxDunId =< 0 -> %% 若神装商店未曾通关，则不在客户端显示
                XSum;
            (XHoliday = #holiday{tbid = ?hd_1050_fire_gift, end_time = EndTime, cli_type = CliType, cli_type_name = CliTypeName}, XSum) -> %% 若神装商店未曾通关，则不在客户端显示
                RemainSec = max(0, EndTime - Now),
                {NewGiftList, _} = holiday_fire_gift:ref_gift_list(Role),
                NewGiftList1 = [F || F = #fire_gift_info{end_time = EndTimeF} <- NewGiftList, Now =< EndTimeF],
                case NewGiftList1 of
                    [_ | _] ->
                        [{XHoliday, RemainSec, CliType, CliTypeName} | XSum];
                    _ ->
                        XSum
                end;
            (XHoliday = #holiday{tbid = ?hd_3052_func_new_week_card, end_time = EndTime, cli_type = CliType, cli_type_name = CliTypeName}, XSum) -> %% 若周卡七天未购买或者领完所有奖励，则不在客户端显示
                RemainSec = max(0, EndTime - Now),
                case holiday_new_week_card:check_open(Role) of
                    {ok, _} ->
                        [{XHoliday, RemainSec, CliType, CliTypeName} | XSum];
                    _ ->
                        XSum
                end;
            (XHoliday = #holiday{bid = XBid, sort_val = SortVal, start_time = StartTime, end_time = EndTime, cli_type = CliType, cli_type_name = CliTypeName}, XSum) when Now >= StartTime ->
                RemainSec = max(0, EndTime - Now),
                case (Now < EndTime orelse EndTime =:= 0) andalso (SortVal > 0) andalso (not lists:member(XBid, ?id_list_filter_show)) of
                    true ->
                        case lists:member(XBid, ?id_list_filter_gain) of
                            false ->
                                case lists:member(XBid, ?id_list_filter_white_acc) of
                                    false ->
                                        [{XHoliday, RemainSec, CliType, CliTypeName} | XSum];
                                    true when IsWhite ->
                                        [{XHoliday, RemainSec, CliType, CliTypeName} | XSum];
                                    _ ->
                                        XSum
                                end;
                            true ->
                                case holiday_rule:is_gain_reward(Role, XHoliday) of
                                    true -> XSum;
                                    _ ->
                                        [{XHoliday, RemainSec, CliType, CliTypeName} | XSum]
                                end
                        end;
                    false ->
                        case lists:member(XBid, ?id_list_forever_show_in_ui) of%% 需要永久显示的,活动过期也需要显示
                            true ->
                                [{XHoliday, RemainSec, CliType, CliTypeName} | XSum];
                            false ->
                                XSum
                        end
                end;
            (_, XSum) ->
                XSum
    end,
    HolidayList2 = lists:foldr(F, [], HolidayList),
    {HolidayList2}.

%% @doc 获取一个活动信息
-spec holiday_one(#role{}, pos_integer()) -> tuple().
holiday_one(Role, Bid) ->
    {CliType, RemainSec, MyAim, AimList, ItemEff, IntArgList, CliReward, RankList} = holiday_lib:qry(Bid, Role),
    {Bid, CliType, RemainSec, MyAim, AimList, ItemEff, IntArgList, CliReward, RankList}.

%% @doc 奖励领取处理
-spec take(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {error, bitstring()} | {ok, bitstring(), #role{}}.
take(Role, Bid, Aim, Arg) ->
    case holiday_lib:get_mod(Bid) of
        undefined -> {error, ?T("没有奖励可领取")};
        holiday_rule_desc -> {error, ?T("没有奖励可领取")};
        Mod ->
            case holiday_lib:get_open_holiday(Role, Bid) of
                Holiday = #holiday{} -> Mod:take(Holiday, Role, Aim, Arg);
                _ -> {error, ?T("活动不存在")}
            end
    end.

%% @doc 是否点击查看过活动
-spec point(#role{}, pos_integer()) -> {ok, #role{}}.
point(Role, Bid) when Bid == ?hd_1036_charge_checkin orelse Bid == ?hd_91036_charge_checkin orelse Bid == ?hd_991036_charge_checkin->
    case holiday_lib:get_open_holiday(Role, Bid) of
        Holiday = #holiday{camp_id = CampId} ->
            {ShowCount, RealCount, RealDay, _, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NewRole = holiday_lib:set_tv_val(CampId, Role, {ShowCount, RealCount, RealDay, ?true, GetAimList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole, Bid),
            NewRole;
        _ -> Role
    end;
point(Role, Bid) when Bid == ?hd_3043_func_carnival orelse Bid == ?hd_93043_func_carnival orelse Bid == ?hd_993043_func_carnival->
    case holiday_lib:get_open_holiday(Role, Bid) of
        Holiday = #holiday{camp_id = CampId} ->
            {_, AwardId, UseLists} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                               {IsPointT, AwardIdT} -> {IsPointT, AwardIdT, []};
                               {IsPointT, AwardIdT, UseListsT} -> {IsPointT, AwardIdT, UseListsT};
                               Temp -> Temp
                           end,
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NewRole = holiday_lib:set_tv_val(CampId, Role, {?true, AwardId, UseLists}, ExpireSec),
            holiday:push_bid_can_reward(NewRole, Bid),
            NewRole;
        _ -> Role
    end;
point(Role, Bid) ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        Holiday = #holiday{camp_id = CampId} when Bid =:= ?hd_3021_func_full_reduction orelse Bid =:= ?hd_93021_func_full_reduction orelse Bid =:= ?hd_993021_func_full_reduction
            orelse Bid =:= ?hd_3027_func_partner_convert orelse Bid =:= ?hd_93027_func_partner_convert orelse Bid =:= ?hd_993027_func_partner_convert ->
            Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
            NewList = lists:keystore(holiday_point, 1, Lists, {holiday_point, ?true}),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NewRole = holiday_lib:set_tv_val(CampId, Role, NewList, ExpireSec),
            holiday:push_bid_can_reward(NewRole, Bid),
            NewRole;
        #holiday{tbid = TBid} when Bid =:= ?hd_7007_func_boss_new orelse Bid =:= ?hd_97007_func_boss_new orelse Bid =:= ?hd_997007_func_boss_new ->
            NewRole = var:set_list_val(Role, day, ?var_day_holiday_first_login_red_point, TBid, ?true),
            holiday:push_bid_can_reward(NewRole, Bid),
            NewRole;
        _ -> Role
    end.
point2(Role, ?hd_91029_charge_gift) ->
    Val = var:get_var(Role, day, ?var_day_hd_1029_point, ?true),
    sys_conn:pack_send(16687, {?hd_91029_charge_gift, Val}),
    var:set_var(Role, day, ?var_day_hd_1029_point, ?false);
point2(Role, Bid) when Bid == ?hd_991030_charge_gift orelse Bid ==  ?hd_991033_charge_gift orelse Bid ==  ?hd_991034_charge_gift ->
    case holiday_lib:qry(Bid, Role) of
        {_CliType, _RemainSec, _MyAim, AimList = [_ | _], _ItemEff, _IntArgList, _CliReward, _RankList} ->
            F = fun({_Aim, _AimStr, Status, _ItemList, _AimIntArgList}, Sum) ->
                case Status of
                    ?holiday_status_not -> Sum + 1;
                    _ -> Sum
                end;
                (_Unknow, Sum) ->
                    ?ERR("[~ts]活动[Bid:~w]奖励红点匹配错误:~w", [Role#role.name, Bid, _Unknow]),
                    Sum
                end,
            Num = lists:foldl(F, 0, AimList),
            IsFirst = var:get_list_val(Role, day, ?var_day_holiday_first_login_red_point, Bid, 0),
            Val = util:if_true(IsFirst =:= 0 andalso Num > 0, ?true, ?false),
            sys_conn:pack_send(16687, {Bid, Val}),
            var:set_list_val(Role, day, ?var_day_holiday_first_login_red_point, Bid, ?true);
        _ -> Role
    end;
point2(Role, Bid) ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{tbid = TBid} ->
            IsFirst = var:get_list_val(Role, day, ?var_day_holiday_first_login_red_point, TBid, 0),
            Val = util:if_true(IsFirst =:= 0, ?true, ?false),
            sys_conn:pack_send(16687, {Bid, Val}),
            NewRole = var:set_list_val(Role, day, ?var_day_holiday_first_login_red_point, TBid, ?true),
            case TBid == ?hd_3048_func_h5_year of
                true ->
                    holiday:push_bid_can_reward(NewRole, Bid);
                _ ->
                    skip
            end,
            NewRole;
        _ -> Role
    end.

%% @doc 推送指定活动奖励情况
-spec push_bid_can_reward(#role{}, Bid::pos_integer()) -> ok.
push_bid_can_reward(Role, Bid) ->
    sys_conn:pack_send(16606, {Bid, get_reward_num(Role, Bid)}),
    ok.

push_bid_can_reward(_Role, Bid, Status) ->
    sys_conn:pack_send(16606, {Bid, Status}),
    ok.

%% @doc 可领取奖励，协议用
-spec can_get_reward(#role{}, 0..3) -> list().
can_get_reward(Role, ?holiday_type_wonderful) ->
    can_get_reward(Role, ?holiday_type_role) ++ can_get_reward(Role, ?holiday_type_opensrv);
can_get_reward(Role, Type) ->
    HolidayList = holiday_lib:list_type_holiday(Role, Type),
    CanGetList = do_can_get_reward(Role, HolidayList, []),
    %% 这里以后分出去；暂时放这里，因为领取完后要调用这个协议（图标ID冲突了，所以屏蔽）
%%    case CanGetList =:= [] of
%%        true when Type =/= ?holiday_type_role -> activity_self:set_activity(?activity_holiday, ?activity_status_end, []);
%%        _ -> ignore
%%    end,
    CanGetList.
do_can_get_reward(_Role, [], R) -> R;
do_can_get_reward(Role, [XHoliday = #holiday{bid = Bid, sort_val = SortVal} | L], R) ->
    R2 = case lists:member(Bid, ?id_list_filter_reward) of
             false when SortVal > 0 ->
                 case holiday_lib:is_open(XHoliday) of
                     false -> R;
                     true ->
                         Num = get_reward_num(Role, Bid),
                         case Num > 0 of
                             false -> R;
                             true -> [{Bid, Num} | R]
                         end
                 end;
             _ -> R
         end,
    do_can_get_reward(Role, L, R2).
get_reward_num(Role, Bid) when Bid =:= ?hd_1008_charge_fund orelse Bid =:= ?hd_91008_charge_fund orelse Bid =:= ?hd_991008_charge_fund ->
    case holiday_lib:qry(Bid, Role) of
        {_CliType, _RemainSec, IsActivate, AimList = [_ | _], _ItemEff, _IntArgList, _CliReward, _RankList} ->
            case IsActivate > 0 of
                true ->
                    F = fun({_Aim, _AimStr, Status, _ItemList, _AimIntArgList}, Sum) ->
                        case Status of
                            ?holiday_status_act ->
                                Sum + 1;
                            _ -> Sum
                        end;
                        (_Unknow, Sum) ->
                            ?ERR("[~ts]活动[Bid:~w]奖励红点匹配错误:~w", [Role#role.name, Bid, _Unknow]),
                            Sum
                        end,
                    Num = lists:foldl(F, 0, AimList),
                    Num;
                _ ->
                    0
            end;
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3002_lev_gift orelse Bid =:= ?hd_93002_lev_gift orelse Bid =:= ?hd_993002_lev_gift ->
    case holiday_lib:get_open_holiday(Role , Bid) of
        #holiday{} ->
            case lev_gift:get_lev_gift_status(Role) of
                true ->
                    ?true;
                _ -> 0
            end;
        _ -> 0
    end;
get_reward_num(_Role, Bid) when Bid =:= ?hd_1011_charge_login orelse Bid =:= ?hd_91011_charge_login orelse Bid =:= ?hd_991011_charge_login
    orelse Bid =:= ?hd_1024_charge_login orelse Bid =:= ?hd_91024_charge_login orelse Bid =:= ?hd_991024_charge_login
    orelse Bid =:= ?hd_1025_charge_login orelse Bid =:= ?hd_91025_charge_login orelse Bid =:= ?hd_991025_charge_login ->
    0;
get_reward_num(Role, Bid) when Bid =:= ?hd_3009_func_groupon orelse Bid =:= ?hd_93009_func_groupon orelse Bid =:= ?hd_993009_func_groupon ->
    case holiday_lib:qry(Bid, Role) of
        {_CliType, RemainSec, _MyAim, _AimList, _ItemEff, IntArgList, _CliReward, _RankList} when RemainSec > 0 andalso RemainSec =< ?day_s->
            {_, Status, _} = list_util:keyfind(?holiday_int_args_status, 1, IntArgList, {?holiday_int_args_status, 1, <<>>}),
            util:if_true(Status =:= 1, 0, 1);
        _ -> 0
    end;
get_reward_num(Role = #role{m_lanterm_adventure = #m_lanterm_adventure{quest_list = L}}, Bid) when Bid =:= ?hd_3018_func_lantern_adventure orelse Bid =:= ?hd_93018_func_lantern_adventure orelse Bid =:= ?hd_993018_func_lantern_adventure ->
    case holiday_lib:get_open_holiday(Role , Bid) of
        #holiday{} ->
            length([Status || #quest{finish = Status}<- L, Status == ?true]);
        _ -> 0
    end;
get_reward_num(Role = #role{m_lanterm_adventure1 = #m_lanterm_adventure1{quest_list = L}}, Bid) when Bid =:= ?hd_3031_func_lantern_adventure orelse Bid =:= ?hd_93031_func_lantern_adventure orelse Bid =:= ?hd_993031_func_lantern_adventure ->
    case holiday_lib:get_open_holiday(Role , Bid) of
        #holiday{} ->
            length([Status || #quest{finish = Status}<- L, Status == ?true]);
        _ -> 0
    end;
get_reward_num(Role = #role{m_lanterm_adventure2 = #m_lanterm_adventure2{quest_list = L}}, Bid) when Bid =:= ?hd_3032_func_lantern_adventure orelse Bid =:= ?hd_93032_func_lantern_adventure orelse Bid =:= ?hd_993032_func_lantern_adventure ->
    case holiday_lib:get_open_holiday(Role , Bid) of
        #holiday{} ->
            length([Status || #quest{finish = Status}<- L, Status == ?true]);
        _ -> 0
    end;
get_reward_num(Role = #role{m_lanterm_adventure3 = #m_lanterm_adventure3{quest_list = L}}, Bid) when Bid =:= ?hd_3033_func_lantern_adventure orelse Bid =:= ?hd_93033_func_lantern_adventure orelse Bid =:= ?hd_993033_func_lantern_adventure orelse Bid =:= ?hd_9993033_func_lantern_adventure ->
    case holiday_lib:get_open_holiday(Role , Bid) of
        #holiday{} ->
            length([Status || #quest{finish = Status}<- L, Status == ?true]);
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3019_func_recruit orelse Bid =:= ?hd_93019_func_recruit orelse Bid =:= ?hd_993019_func_recruit ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            util:if_true(var:get_var(Role, day, ?var_day_holiday_recruit_free_count, 0) < 1, 1, 0);
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3021_func_full_reduction orelse Bid =:= ?hd_93021_func_full_reduction orelse Bid =:= ?hd_993021_func_full_reduction
    orelse Bid =:= ?hd_3027_func_partner_convert orelse Bid =:= ?hd_93027_func_partner_convert orelse Bid =:= ?hd_993027_func_partner_convert ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{camp_id = CampId} ->
            List = holiday_lib:get_tv_val(CampId, Bid, Role),
            case lists:keyfind(holiday_point, 1, List) of
                {_, ?true} -> 0;
                _ -> ?true
            end;
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_dial = #m_holiday_dial{award_list = List}}, Bid) when Bid =:= ?hd_3022_func_dial orelse Bid =:= ?hd_93022_func_dial orelse Bid =:= ?hd_993022_func_dial ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            Flag = var:get_var(Role, day, ?var_day_dial_free, 0),
            case [State|| {_, State} <- List, State == 1] of
                _ when Flag == 0 -> 1;
                [] -> 0;
                _ -> 1
            end;
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3024_func_break_egg orelse Bid =:= ?hd_93024_func_break_egg orelse Bid =:= ?hd_993024_func_break_egg ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{tbid = TBid} ->
            {_, HasCount} = package:count(by_base_id, break_egg_data:get_const(item_bid), Role#role.p_bag),
            IsFirst = var:get_list_val(Role, day, ?var_day_holiday_first_login_red_point, TBid, 0),
            case IsFirst =:= 0 andalso HasCount > 0 of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end;
get_reward_num(_Role, Bid) when Bid =:= ?hd_1031_charge_holy_eqm orelse Bid =:= ?hd_91031_charge_holy_eqm orelse Bid =:= ?hd_991031_charge_holy_eqm ->
    IsPoint = util:get(holiday_holy_eqm_point, 0),
    put(holiday_holy_eqm_point, 0),
    IsPoint;
get_reward_num(#role{m_holiday_accumulate = #m_holiday_accumulate{day_state = State}}, Bid) when Bid =:= ?hd_1021_accumulate_day -> %% 新版积天豪礼红点计算
    case State of
        ?holiday_status_act -> 1;
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_1036_charge_checkin orelse Bid =:= ?hd_91036_charge_checkin orelse Bid =:= ?hd_991036_charge_checkin ->
    case holiday_lib:qry(Bid, Role) of
        {_CliType, _RemainSec, _MyAim, AimList = [_ | _], _ItemEff, IntArgList, _CliReward, _RankList} ->
            {_, IsRedPoint, _} = list_util:keyfind(3, 1, IntArgList, {3, 0, <<>>}),
            F = fun({_Aim, _AimStr, Status, _ItemList, _AimIntArgList}, Sum) ->
                case Status of
                    ?holiday_status_act ->
                        Sum + 1;
                    _ -> Sum
                end;
                (_Unknow, Sum) ->
                    ?ERR("[~ts]活动[Bid:~w]奖励红点匹配错误:~w", [Role#role.name, Bid, _Unknow]),
                    Sum
                end,
            NumT = lists:foldl(F, 0, AimList),
            Num = util:if_true(IsRedPoint == ?true, NumT, NumT + 1),
            Num;
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_boss_new =  #m_holiday_boss_new{count = Count, order_id = OrderId}}, Bid) when Bid =:= ?hd_7007_func_boss_new orelse Bid =:= ?hd_97007_func_boss_new orelse Bid =:= ?hd_997007_func_boss_new ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            case Count > 0 andalso OrderId =< ?holiday_boss_new_every_order_num of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_boss =  #m_holiday_boss{count = Count, order_id = OrderId}}, Bid) when Bid =:= ?hd_7006_func_boss orelse Bid =:= ?hd_97006_func_boss orelse Bid =:= ?hd_997006_func_boss ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            case Count > 0 andalso OrderId =< holiday_boss_data:max_order() of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3034_func_recruit_elite orelse Bid =:= ?hd_93034_func_recruit_elite orelse Bid =:= ?hd_993034_func_recruit_elite ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            util:if_true(var:get_var(Role, day, ?var_day_holiday_recruit_elite_free_count, 0) < 1, 1, 0);
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3051_func_recruit_lucky orelse Bid =:= ?hd_93051_func_recruit_lucky orelse Bid =:= ?hd_993051_func_recruit_lucky ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            util:if_true(var:get_var(Role, day, ?var_day_holiday_recruit_lucky_free_count, 0) < 1, 1, 0);
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3035_func_predict orelse Bid =:= ?hd_93035_func_predict orelse Bid =:= ?hd_993035_func_predict ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            FreeTime1 = holiday_predict:get_free_ref_time(?holiday_predict_type_1) - holiday_predict:get_ref_time(Role, ?holiday_predict_type_1),
            FreeTime2 = holiday_predict:get_free_ref_time(?holiday_predict_type_2) - holiday_predict:get_ref_time(Role, ?holiday_predict_type_2),
            util:if_true((FreeTime1 > 0 orelse FreeTime2 > 0), ?true, ?false);
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_term_begins = #m_holiday_term_begins{order_id = OrderId, fight_count = FightCount, order_endtime = OrderEndTime}}, Bid) when Bid =:= ?hd_7008_func_term_begins orelse Bid =:= ?hd_97008_func_term_begins orelse Bid =:= ?hd_997008_func_term_begins ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            Now = date:unixtime(),
            Flag = case OrderId > ?holiday_term_begins_all_order of
                       false ->
                           FightCount > 0;
                       _ ->
                           false
                   end,
            case Now > OrderEndTime of
                false ->
                    PaperId = holiday_term_begins_data:get_const(paper_item_id),
                    {_, PaperNum} = package:count(by_base_id, PaperId, Role#role.p_bag),
                    util:if_true(Flag orelse PaperNum > 100, ?true, ?false);
                _ ->
                    PaperId = holiday_term_begins_data:get_const(paper_item_id),
                    {_, PaperNum} = package:count(by_base_id, PaperId, Role#role.p_bag),
                    {ItemId, _} = holiday_term_begins_data:get_const(boss_fight_cost),
                    {_, HasNum} = package:count(by_base_id, ItemId, Role#role.p_bag),
                    util:if_true(Flag orelse PaperNum > 100 orelse HasNum > 0, ?true, ?false)
            end;
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_petard = #m_holiday_petard{petard_reward = PetardReward}}, Bid) when Bid =:= ?hd_3037_func_petard orelse Bid =:= ?hd_93037_func_petard orelse Bid =:= ?hd_993037_func_petard ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            PaperId =  holiday_petard_data:get_const(meteor_bid),
            {_, PaperNum} = package:count(by_base_id, PaperId, Role#role.p_bag),
            Flag = lists:keyfind(?holiday_petard_reward_act, 2, PetardReward),
            util:if_true(PaperNum > 0 orelse Flag =/= false, 1, 0);
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_merge_goal = #m_merge_goal{reward = RewardList}}, Bid) when Bid =:= ?hd_3039_fun_merge_goal orelse Bid =:= ?hd_93039_fun_merge_goal orelse Bid =:= ?hd_993039_fun_merge_goal orelse Bid =:= ?hd_9993039_fun_merge_goal->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            {_SysTemCampId, Score, MaxScore} =  sys_env:get(merge_goal, {0, 0, 0}),
            {NowLev, _NowScore, _NowMaxScore} = holiday_merge_goal_mgr:get_lev_score(Score, MaxScore),
            RewardNum = length([Id || Id <- RewardList, Id =< NowLev]),
            CanNum = max(0, NowLev - RewardNum - 1),
            CanNum;
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3041_func_sprite_lottery orelse Bid =:= ?hd_93041_func_sprite_lottery orelse Bid =:= ?hd_993041_func_sprite_lottery ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            util:if_true(var:get_var(Role, day, ?var_day_holiday_sprite_lottery_count, 0) < 1, 1, 0);
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3042_func_return_exchange orelse Bid =:= ?hd_93042_func_return_exchange orelse Bid =:= ?hd_993042_func_return_exchange ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->   %% 不再根据物品推送红点
%%            ItemId = holiday_return_new_data:get_const(exchange_item_id),
%%            {_, ItemNum} = package:count(by_base_id, ItemId, Role#role.p_bag),
            0;
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3043_func_carnival orelse Bid =:= ?hd_93043_func_carnival orelse Bid =:= ?hd_993043_func_carnival ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{camp_id = CampId} ->
            {IsPoint, _} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                               {IsPointT, AwardIdT} -> {IsPointT, AwardIdT};
                               {IsPointT, AwardIdT, _} -> {IsPointT, AwardIdT};
                               Temp -> Temp
                           end,
            util:if_true(IsPoint < 1, 1, 0);
        _ -> 0
    end;
get_reward_num(Role, Bid) when Bid =:= ?hd_3048_func_h5_year orelse Bid =:= ?hd_93048_func_h5_year orelse Bid =:= ?hd_993048_func_h5_year ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{tbid = TBid} ->
            IsFirst = var:get_list_val(Role, day, ?var_day_holiday_first_login_red_point, TBid, 0),
            case IsFirst =:= 0 of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_valentines = #m_holiday_valentines{reward = RewardList}}, Bid) when Bid =:= ?hd_3049_func_valentines orelse Bid =:= ?hd_93049_func_valentines orelse Bid =:= ?hd_993049_func_valentines ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{} ->
            {_SysTemCampId, Score, MaxScore} =  sys_env:get(valentines_score, {0, 0, 0}),
            {NowLev, _NowScore, _NowMaxScore} = holiday_valentines:get_lev_score(Score, MaxScore),
            RewardNum = length([Id || Id <- RewardList, Id =< NowLev]),
            CanNum = max(0, NowLev - RewardNum - 1),
            LoginFlag = var:get_var(Role, day, ?var_day_holiday_valentines_login, ?false),
            Flag = util:if_true(CanNum > 0 orelse LoginFlag =:= ?false, 1, 0),
            Flag;
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_new_week_card = #m_holiday_new_week_card{award_list = List, day = Day}}, Bid) when Bid =:= ?hd_3052_func_new_week_card orelse Bid =:= ?hd_93052_func_new_week_card orelse Bid =:= ?hd_993052_func_new_week_card ->
    case holiday_new_week_card:check_open(Role) of
        {ok, AllAwardList} ->
            LoginFlag = var:get_var(Role, day, ?var_day_holiday_new_week_card_login, ?false),
            Fun = fun({Id, _, _}) ->
                RFlag = lists:member(Id,List),
                case Day >= Id andalso RFlag =:= false of
                    true ->
                        true;
                    _ ->
                        false
                end
            end,
            CanNum = lists:any(Fun, AllAwardList),
            Flag = util:if_true(CanNum =:= true orelse LoginFlag =:= ?false, 1, 0),
            Flag;
        _ -> 0
    end;
get_reward_num(Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{times = Time}}, Bid) when Bid =:= ?hd_3053_func_practise_tower orelse Bid =:= ?hd_93053_func_practise_tower orelse Bid =:= ?hd_993053_func_practise_tower->
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{end_time = EndTime} ->
            Now = date:unixtime(),
            case EndTime - Now > ?day_s of
                true ->
                    Time;
                _ ->
                    0
            end;
        _ -> 0
    end;
get_reward_num(Role, Bid) ->
    case holiday_lib:qry(Bid, Role) of
        {_CliType, _RemainSec, _MyAim, AimList = [_ | _], _ItemEff, _IntArgList, _CliReward, _RankList} ->
            F = fun({_Aim, _AimStr, Status, _ItemList, _AimIntArgList}, Sum) ->
                        case Status of
                            ?holiday_status_act ->
                                Sum + 1;
                            _ -> Sum
                        end;
                   (_Unknow, Sum) ->
                        ?ERR("[~ts]活动[Bid:~w]奖励红点匹配错误:~w", [Role#role.name, Bid, _Unknow]),
                        Sum
                end,
            Num = lists:foldl(F, 0, AimList),
            Num;
        _ -> 0
    end.
