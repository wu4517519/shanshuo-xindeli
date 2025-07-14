%%----------------------------------------------------
%% 开服周卡（配置为永久活动，未充值或者领取全部奖励后隐藏图标）
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

-module(holiday_new_week_card).
-export([
    init/0
    ,zero_flush/1
    ,login/1
    ,push_base_info/1
    ,check_open/1
    ,get_award/2
    ,fire/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_new_week_card.hrl").
-include("var.hrl").
-include("timer.hrl").
-include("activity.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_new_week_card{}.
init() -> #m_holiday_new_week_card{}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_new_week_card = MH = #m_holiday_new_week_card{camp_id = OldCampId, is_buy = OldFlag, buy_time = OldBuyTime}}) ->
    NewRole =
        case holiday_lib:get_open_holiday(Role, [?hd_3052_func_new_week_card, ?hd_93052_func_new_week_card, ?hd_993052_func_new_week_card]) of
            #holiday{camp_id = OldCampId, reward = [Reward, _]} ->
                case OldFlag of
                    ?true ->
                        MaxDay = length(Reward),
                        NowDay = date:day_diff(OldBuyTime, date:unixtime()) + 1,
                        NewMH = MH#m_holiday_new_week_card{day = min(MaxDay, NowDay)},
                        NRole1 = Role#role{m_holiday_new_week_card = NewMH},
                        NRole1;
                    _ ->
                        Role
                end;
            #holiday{camp_id = NewCampId, reward = [Reward, _]} ->
                Now = date:unixtime(),
                EndTime = date:unixtime({zero, Now}) + ?day_s(length(Reward)) - 1,
                NewMH = MH#m_holiday_new_week_card{camp_id = NewCampId, start_time = Now, end_time = EndTime, day = 0, is_buy = ?false, buy_time = 0, award_list = [], ext = []},
                NRole1 = Role#role{m_holiday_new_week_card = NewMH},
                NRole1;
            _ ->
                NewMH = MH#m_holiday_new_week_card{camp_id = 0, start_time = 0, end_time = 0, day = 0, is_buy = ?false, buy_time = 0, award_list = [], ext = []},
                NRole1 = Role#role{m_holiday_new_week_card = NewMH},
                NRole1
        end,
    holiday:push_bid_can_reward(NewRole, ?hd_3052_func_new_week_card),
    push_base_info(NewRole),
    NewRole1 = var:set_var(NewRole, day, ?var_day_holiday_new_week_card_login, ?true),
    {ok, NewRole1}.

%% @doc 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_new_week_card = MH = #m_holiday_new_week_card{camp_id = OldCampId}}) ->
    NewRole =
        case holiday_lib:get_open_holiday(Role, [?hd_3052_func_new_week_card, ?hd_93052_func_new_week_card, ?hd_993052_func_new_week_card]) of
            #holiday{camp_id = OldCampId} ->
                Role;
            #holiday{camp_id = NewCampId, reward = [Reward, _]} ->
                Now = date:unixtime(),
                EndTime = date:unixtime({zero, Now}) + ?day_s(length(Reward)) - 1,
                NewMH = MH#m_holiday_new_week_card{camp_id = NewCampId, start_time = Now, end_time = EndTime, day = 0, is_buy = ?false, buy_time = 0, award_list = [], ext = []},
                NRole1 = Role#role{m_holiday_new_week_card = NewMH},
                NRole1;
            _ ->
                NewMH = MH#m_holiday_new_week_card{camp_id = 0, start_time = 0, end_time = 0, day = 0, is_buy = ?false, buy_time = 0, award_list = [], ext = []},
                NRole1 = Role#role{m_holiday_new_week_card = NewMH},
                NRole1
        end,
    holiday:push_bid_can_reward(NewRole, ?hd_3052_func_new_week_card),
    push_base_info(NewRole),
    {ok, NewRole}.


%% @doc 开服周卡信息
-spec push_base_info(#role{}) -> ok.
push_base_info(Role = #role{m_holiday_new_week_card = #m_holiday_new_week_card{award_list = AwardList, day = Day, is_buy = BuyFlag, buy_time = BuyTime, end_time = EndTime}}) ->
    {AllAwardList, PackageId} = case holiday_lib:get_open_holiday(Role, [?hd_3052_func_new_week_card, ?hd_93052_func_new_week_card, ?hd_993052_func_new_week_card]) of
                       #holiday{reward = [Reward, ChargeId]} ->
                           {Reward, ChargeId};
                       _ ->
                           {[], 0}
                   end,
    Fun = fun({Id, AcvId, Award}, Acc) ->
        case BuyFlag of
            ?true ->
                case lists:member(Id, AwardList) of
                    true ->
                        [{Id, AcvId, ?holiday_new_week_card_status_gain, 0, Award} | Acc];
                    _ ->
                        case Day >= Id of
                            true ->
                                [{Id, AcvId, ?holiday_new_week_card_status_act, 0, Award} | Acc];
                            _ ->
                                [{Id, AcvId, ?holiday_new_week_card_status_not, date:unixtime({zero, BuyTime}) + ?day_s(Id - 1), Award} | Acc]
                        end
                end;
            _ ->
                [{Id, AcvId, ?holiday_new_week_card_status_not, 0, Award} | Acc]
        end
    end,
    CliInfo = lists:foldl(Fun, [], AllAwardList),
    TrueTime = util:if_true(BuyFlag =:= ?true, 0, EndTime),
    sys_conn:pack_send(16653, {BuyFlag, TrueTime, PackageId, CliInfo}),
    ok.

%% @doc 领取开服周卡每日奖励
-spec get_award(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_award(Role = #role{m_holiday_new_week_card = MH = #m_holiday_new_week_card{day = Day, award_list = AwardList, is_buy = BuyFlag}}, Id) ->
    case check_open(Role) of
        {ok, AllAwardList} ->
            case BuyFlag of
                ?true ->
                    case lists:member(Id, AwardList) of
                        false ->
                            case Day >= Id of
                                true ->
                                    Reward = case lists:keyfind(Id, 1, AllAwardList) of
                                                 {Id, _, Award} ->
                                                     Award;
                                                 _ ->
                                                     []
                                             end,
                                    Gain = format:val_to_gain(Reward, holiday_new_week_card_gain),
                                    case role_gain:do_notice(Role, Gain) of
                                        {ok, NRole} ->
                                            log:log_gain(Gain, Role, NRole, util:fbin(?LS("运营活动_开服周卡每日奖励"), []), util:fbin(?LS("id:~w"), [Id])),
                                            NewAwardList = [Id | AwardList],
                                            NRole1 = NRole#role{m_holiday_new_week_card = MH#m_holiday_new_week_card{award_list = NewAwardList}},
                                            holiday:push_bid_can_reward(NRole1, ?hd_3052_func_new_week_card),
                                            push_base_info(NRole1),
                                            {ok, NRole1};
                                        _ ->
                                            {false, ?T("领取失败")}
                                    end;
                                _ ->
                                    {false, ?T("奖励未可领取")}
                            end;
                        _ ->
                            {false, ?T("您已领取该奖励")}
                    end;
                _ ->
                    {false, ?T("您尚未激活超值周卡")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 激活
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{m_holiday_new_week_card = MH = #m_holiday_new_week_card{camp_id = CampId, is_buy = BuyFlag, end_time = EndTime}}, Opt = #{sn := Sn, package_id := PackageId, money := Money}) ->
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_3052_func_new_week_card, ?hd_93052_func_new_week_card, ?hd_993052_func_new_week_card]) of
        #holiday{camp_id = CampId, reward = [_, PackageId]} ->
            case BuyFlag of
                ?false when EndTime > Now ->
                    NRole1 = Role#role{m_holiday_new_week_card = MH#m_holiday_new_week_card{is_buy = ?true, buy_time = Now, day = 1}},
                    push_base_info(NRole1),
                    holiday:push_bid_can_reward(NRole1, ?hd_3052_func_new_week_card),
                    {ok, NRole1};
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_开服周卡"), util:fbin("开服周卡充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 检查是否开启
-spec check_open(#role{}) -> {ok, pos_integer()} | false.
check_open(Role = #role{m_holiday_new_week_card = #m_holiday_new_week_card{camp_id = CampId, end_time = EndTime, is_buy = BuyFlag, award_list = AwardList}}) ->
    AllAwardList = case holiday_lib:get_open_holiday(Role, [?hd_3052_func_new_week_card, ?hd_93052_func_new_week_card, ?hd_993052_func_new_week_card]) of
                       #holiday{reward = [Reward, _]} ->
                           Reward;
                       _ ->
                           []
                   end,
    Now = date:unixtime(),
    Fun = fun({Id, _, _}) ->
        lists:member(Id, AwardList)
    end,
    Flag = lists:all(Fun, AllAwardList),
    case (CampId =/= 0 andalso EndTime > Now) orelse (BuyFlag =:= ?true andalso Flag =:= false) of
        true ->
            {ok, AllAwardList};
        _ ->
            false
    end.

