%%----------------------------------------------------
%% 段位赛战令
%%
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(arena_elite_war_order).
-export([
    zero_flush/1
    ,init/0
    ,login/1
    ,init_war_order/1
    ,apply_timer/1
    ,add_win_count/1
    ,push_base/1
    ,take_lev_reward/2
    ,fire/2
    ,is_charge_arena_elite_war_order/2
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("var.hrl").

%% 2020/3/26更新之前激活段位赛战令的玩家补发
reissue(Role = #role{id = RoleId, name = Name, m_arena_elite_war_order = WarOrder = #m_arena_elite_war_order{period = OldPeriod, rmb_status = OldRmbStatus, win_count = OldWinCount}}) ->
    case var:get_var(Role, other, ?var_other_arena_elite_war_order_reissue, ?false) of
        ?false ->
            case OldRmbStatus of
                ?true when OldPeriod =/= 0 ->
                    NRole = var:set_var(Role, other, ?var_other_arena_elite_war_order_reissue, ?true),
                    BuyGet =  arena_elite_war_order_data:get_buy_get(OldPeriod),
                    NewWinCount = OldWinCount + BuyGet,
                    NRole1 = NRole#role{m_arena_elite_war_order = WarOrder#m_arena_elite_war_order{win_count = NewWinCount}},
                    {ok, NRole2} = mail:add(NRole1, {util:fbin("王者之证赠送邮件", []), util:fbin("亲爱的冒险者大人，由于超凡段位赛王者之证进阶卡规则调整，您已激活进阶卡，系统为您新增激活4阶奖励，请前往超凡段位赛玩法王者之证领取，祝游戏愉快", []), [], [], ?LS("王者之证赠送邮件"), ?day_s + date:unixtime()}),
                    ?INFO("玩家~w，Name:~ts执行了段位赛战令胜场数增加", [RoleId, Name]),
                    {ok, NRole2};
                _ ->
                    ?INFO("玩家Name:~ts不执行段位赛战令胜场数增加", [Name]),
                    NRole1 = var:set_var(Role, other, ?var_other_arena_elite_war_order_reissue, 2),
                    {ok, NRole1}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 初始化
init() ->
    #m_arena_elite_war_order{}.

%% @doc 初始化战令,段位赛开启时同步开启战令
init_war_order(Role = #role{m_arena_elite_war_order = WarOrder = #m_arena_elite_war_order{period = Period}}) ->
    NewRole = case Period =:= 0 of
                  true ->
                      PeriodDay = arena_elite_war_order_data:get_period_day(2),
                      Now = date:unixtime(),
                      EndTime = Now + date:now_diff(PeriodDay,{0,0,0}),
                      %% 2019.12.03需求：新开启战令的直接从第2期开始
                      NRole = Role#role{m_arena_elite_war_order = WarOrder#m_arena_elite_war_order{start_time = Now, period = 2, period_day = 1, end_time = EndTime, win_count = 0, rmb_status = 0, card = [], lev_reward = []}},
                      Timer1 = #timer{id = arena_elite_war_order_point, timeout = 2 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
                      NRole1 = role_timer:set(Timer1, NRole),
                      NRole1;
                  _ ->
                      Role
              end,
    NewRole.

%% 初始化、换期后过两秒才推送红点
apply_timer(Role) ->
    sys_conn:pack_send(24954, {?true}),
    {ok, Role}.


%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role0 = #role{m_arena_elite_war_order = #m_arena_elite_war_order{period = Period}}) ->
    {ok, Role} = reissue(Role0),
    NewRole = case Period =:= 0 of
                  true ->
                      case arena_elite_lib:check_open(Role) of
                          {false, _Msg} ->
                              Role;
                          _ ->
                              init_war_order(Role)
                      end;
                  _ ->
                      Role
              end,
    {ok, NewRole}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_arena_elite_war_order = #m_arena_elite_war_order{period = 0}}) ->
    NewRole = case arena_elite_lib:check_open(Role) of
                  {false, _Msg} ->
                      Role;
                  _ ->
                      init_war_order(Role)
              end,
    {ok, NewRole};
zero_flush(Role = #role{m_arena_elite_war_order = WarOrder = #m_arena_elite_war_order{start_time = StartTime, period = Period}}) ->
    MaxPeriodDay = arena_elite_war_order_data:get_period_day(Period),
    MaxPeriod = arena_elite_war_order_data:max_period(),
    Now = date:unixtime(),
    NewPeriodDay = date:day_diff(StartTime, Now) + 1,
    NewRole = case NewPeriodDay > MaxPeriodDay of
                  false ->
                      Role#role{m_arena_elite_war_order = WarOrder#m_arena_elite_war_order{period_day = NewPeriodDay}};
                  _ ->  %% 新周期
                      NRole = #role{m_arena_elite_war_order = NewWarOrder} =  award_mail(Role),     %% 邮件补发未领取奖励
                      NewPeriodDay1 = NewPeriodDay rem MaxPeriodDay,
                      NewPeriodDay2 = util:if_true(NewPeriodDay1 =:= 0, MaxPeriodDay, NewPeriodDay1),
                      NewStartTime = date:unixtime(zero) - ?day_s(NewPeriodDay2 - 1),
                      CrossPeriod = util:if_true(NewPeriodDay1 =:= 0, trunc(NewPeriodDay/MaxPeriodDay) -1, trunc(NewPeriodDay/MaxPeriodDay)),
                      NewPeriod = min(Period + CrossPeriod, MaxPeriod),
                      NewMaxPeriodDay = arena_elite_war_order_data:get_period_day(NewPeriod),
                      NewEndTime = NewStartTime + ?day_s(NewMaxPeriodDay) - 1,
                      NRole1 = NRole#role{m_arena_elite_war_order = NewWarOrder#m_arena_elite_war_order{period = NewPeriod, start_time = NewStartTime, period_day = NewPeriodDay2, end_time = NewEndTime, win_count = 0, rmb_status = 0, card = [], lev_reward = []}},
                      Timer1 = #timer{id = arena_elite_war_order_point, timeout = 2 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
                      NRole2 = role_timer:set(Timer1, NRole1),
                      NRole2
              end,
    {ok, NewRole}.

%% 邮件补发未领取奖励
award_mail(Role = #role{m_arena_elite_war_order = WarOrder = #m_arena_elite_war_order{win_count = WinCount, lev_reward = LevReward, period = Period, rmb_status = RmbStatus}}) ->
    Lev = arena_elite_war_order_data:get_lev({Period, WinCount}),
    case arena_elite_war_order_data:lev_reward_list(Period) of
        LevRewardCfg = [_ | _] ->
            CanGetLevReward = [LevCfg || LevCfg <- LevRewardCfg, Lev >= LevCfg],
            Fun = fun(LevT, {AllRewardT, LevRewardT}) ->
                RewardT = arena_elite_war_order_data:get_lev_reward({Period, LevT}),
                RmbRewardT = arena_elite_war_order_data:get_rmb_lev_reward({Period, LevT}),
                case lists:keyfind(LevT, 1, LevRewardT) of
                    false ->  %% 本等级级都没有领取过
                        case RmbStatus == ?true of
                            true -> %% 可领取付费奖励
                                Reward1 = item_lib:merge(RewardT, RmbRewardT),
                                NAllRewardT = item_lib:merge(Reward1, AllRewardT),
                                NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?true}),
                                {NAllRewardT, NLevRewardT};
                            _ ->
                                case RewardT of
                                    [_ | _] ->
                                        NAllRewardT = item_lib:merge(RewardT, AllRewardT),
                                        NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?false}),
                                        {NAllRewardT, NLevRewardT};
                                    _ -> %% 因为没有普通奖励，就不处理
                                        {AllRewardT, LevRewardT}
                                end
                        end;
                    {_, ?true, ?false} when RmbStatus == ?true ->  %% 付费奖励未领取
                        NAllRewardT = item_lib:merge(RmbRewardT, AllRewardT),
                        NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?true}),
                        {NAllRewardT, NLevRewardT};
                    _ ->  %% 其他情况没有可领取的奖励
                        {AllRewardT, LevRewardT}
                end
                  end,
            {AllReward, NewLevReward} = lists:foldl(Fun, {[], LevReward}, CanGetLevReward),
            case AllReward =:= [] of
                true ->
                    Role;
                _ ->
                    {Assets, Items} = format:split_assets_items(AllReward),
                    {ok, NRole} = mail:add(Role, {util:fbin(?T("王者之证奖励补发"), []), color:msg(?T("亲爱的冒险者大人：\n这是您在上期~ts活动未领取的奖励，请查收！"), [{green, ?T("王者之证")}]), Assets, Items, ?LS("王者之证奖励补发"), ?day_s + date:unixtime()}),
                    NewRole = NRole#role{m_arena_elite_war_order = WarOrder#m_arena_elite_war_order{lev_reward = NewLevReward}},
                    NewRole
            end;
        _ ->
            Role
    end.

%% @doc 段位赛战令基本信息
-spec push_base(#role{}) -> ok.
push_base(#role{m_arena_elite_war_order = #m_arena_elite_war_order{period = Period, period_day = PeriodDay, end_time = EndTime, win_count = WinCount, rmb_status = RmbStatus, lev_reward = LevReward}}) ->
    Lev = arena_elite_war_order_data:get_lev({Period, WinCount}),
    sys_conn:pack_send(24952, {Period, PeriodDay, EndTime, Lev, RmbStatus, WinCount, LevReward}),
    ok.

%% @doc 领取等级奖励
-spec take_lev_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
take_lev_reward(Role = #role{m_arena_elite_war_order = WarOrder = #m_arena_elite_war_order{win_count = WinCount, lev_reward = LevReward, period = Period, rmb_status = RmbStatus}}, 0) ->  %% 一键领取
    Lev = arena_elite_war_order_data:get_lev({Period, WinCount}),
    case arena_elite_war_order_data:lev_reward_list(Period) of
        LevRewardCfg = [_ | _] ->
            CanGetLevReward = [LevCfg || LevCfg <- LevRewardCfg, Lev >= LevCfg],
            Fun = fun(LevT, {AllRewardT, LevRewardT}) ->
                RewardT = arena_elite_war_order_data:get_lev_reward({Period, LevT}),
                RmbRewardT = arena_elite_war_order_data:get_rmb_lev_reward({Period, LevT}),
                case lists:keyfind(LevT, 1, LevRewardT) of
                    false ->  %% 本等级级都没有领取过
                        case RmbStatus == ?true of
                            true -> %% 可领取付费奖励
                                Reward1 = item_lib:merge(RewardT, RmbRewardT),
                                NAllRewardT = item_lib:merge(Reward1, AllRewardT),
                                NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?true}),
                                {NAllRewardT, NLevRewardT};
                            _ ->
                                case RewardT of
                                    [_ | _] ->
                                        NAllRewardT = item_lib:merge(RewardT, AllRewardT),
                                        NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?false}),
                                        {NAllRewardT, NLevRewardT};
                                    _ -> %% 因为没有普通奖励，就不处理
                                        {AllRewardT, LevRewardT}
                                end
                        end;
                    {_, ?true, ?false} when RmbStatus == ?true ->  %% 付费奖励未领取
                        NAllRewardT = item_lib:merge(RmbRewardT, AllRewardT),
                        NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?true}),
                        {NAllRewardT, NLevRewardT};
                    _ ->  %% 其他情况没有可领取的奖励
                        {AllRewardT, LevRewardT}
                end
                  end,
            {AllReward, NewLevReward} = lists:foldl(Fun, {[], LevReward}, CanGetLevReward),
            case AllReward =:= [] of
                true ->
                    {false, ?T("没有可领取的奖励")};
                _ ->
                    GL = format:val_to_gain(AllReward, arena_elite_war_order),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?LS("段位赛战令"), util:fbin("一键领取，等级~w，特权：~w，领取前~w", [Lev, RmbStatus, LevReward])),
                            NewRole = NRole#role{m_arena_elite_war_order = WarOrder#m_arena_elite_war_order{lev_reward = NewLevReward}},
                            push_base(NewRole),
                            {ok, NewRole}
                    end
            end;
        _ ->
            {false, ?T("当前不在活动期间")}
    end;
take_lev_reward(Role, _) ->
    {ok, Role}.

%% @doc 激活购买
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{name = Name, m_arena_elite_war_order = WarOrder = #m_arena_elite_war_order{period = Period, card = CardL, win_count = OldWinCount}}, Opt = #{sn := Sn, package_id := PackageId, money := Money}) ->
    case arena_elite_war_order_data:charge({Period, PackageId}) of
        CardId when is_integer(CardId) ->
            case lists:keyfind(CardId, 1, CardL) of
                false ->
                    BuyGet =  arena_elite_war_order_data:get_buy_get(Period),
                    Reward =  arena_elite_war_order_data:get_card_award({Period, CardId}),
                    Gain = format:val_to_gain(Reward, arena_elite_war_order),
                    case role_gain:do_notice(Role, Gain) of
                        {false, _} ->
                            ?ERR("~w购买段位赛战令礼包~w失败", [Role#role.name, CardId]),
                            {ok, Role};
                        {ok, Role1} ->
                            NewCardL = lists:keystore(CardId, 1, CardL, {CardId, 1}),
                            NewWinCount = OldWinCount + BuyGet,
                            NewRole = Role1#role{m_arena_elite_war_order = WarOrder#m_arena_elite_war_order{card = NewCardL, rmb_status = ?true, win_count = NewWinCount}},
                            log:log_gain(Gain, Role, NewRole, ?LS("段位赛战令"), util:fbin("段位赛战令进阶卡:~w", [CardId])),
                            notice:broadcast(rumor_left_top, color:msg(?T("恭喜~ts玩家激活~ts进阶奖励，冒险大陆再添一位冒险勇士！"), [{role, Name}, arena_elite_war_order_data:period_name(Period)])),
                            push_base(NewRole),
                            {ok, NewRole}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("段位赛战令"), util:fbin("段位赛战令充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 增加胜场数
-spec add_win_count(#role{}) -> #role{}.
add_win_count(Role = #role{m_arena_elite_war_order = WarOrder = #m_arena_elite_war_order{win_count = WinCount}}) ->
    NewWinCount = WinCount + 1,
    NewRole = Role#role{m_arena_elite_war_order = WarOrder#m_arena_elite_war_order{win_count = NewWinCount}},
    push_base(NewRole),
    NewRole.

%% 检查这个充值ID对应的礼包是否可购买,true为可以购买
-spec is_charge_arena_elite_war_order(#role{}, pos_integer()) -> boolean().
is_charge_arena_elite_war_order(#role{m_arena_elite_war_order = #m_arena_elite_war_order{period = Period, card = CardL}}, ChargeId) ->
    case arena_elite_war_order_data:charge({Period, ChargeId}) of
        CardId when is_integer(CardId) ->
            case Period =:= 0 of
                false -> %% 已开启段位赛战令
                    case lists:keyfind(CardId, 1, CardL) of
                        false -> true;
                        _ -> false
                    end;
                _ -> false
            end;
        _ -> true
    end.


