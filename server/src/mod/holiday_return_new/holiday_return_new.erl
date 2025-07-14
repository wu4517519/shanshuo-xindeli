%%----------------------------------------------------
%% 新版回归活动
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_return_new).
-export([
    login/1
    ,ready/1
    ,zero_flush/1
    ,return_first_charge_log/2
    ,init/0
    ,check_open/1
    ,push/1
    ,push_gift_info/1
    ,push_sign_info/1
    ,take_return_gift/1
    ,take_sign_award/2
    ,get_exchange_info/1
    ,take_exchange/2
    ,is_return/1
    ,do_is_return/1
    ,send_return/3
    ,send_return_award/2
    ,calc_period2/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_return_new.hrl").
-include("activity.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("arena_team.hrl").
-include("holiday.hrl").

%% 初始化
init() -> #m_holiday_return_new{}.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_return_new = MHolidayReturnNew = #m_holiday_return_new{period = OldPeriod}}) ->
    NewRole = case check_open(Role) of
                  {ok, _} -> %% 当前正在开启中
                      activity_self:set_activity(?activity_icon_holiday_return_new, ?activity_status_start, []),
                      Role;
                  _ ->
                      {Period, StartTime, EndTime} = calc_period(Role),
                      if
                          Period =:= 0 -> %% 活动未开启
                              activity_self:set_activity(?activity_icon_holiday_return_new, ?activity_status_end, []),
                              Role;
                          OldPeriod =/= Period -> %% 换期
                              activity_self:set_activity(?activity_icon_holiday_return_new, ?activity_status_start, []),
                              Role;
                          true -> %% 当前正在开启中
                              activity_self:set_activity(?activity_icon_holiday_return_new, ?activity_status_start, []),
                              Role
                      end
              end,
    role_robot:sync_role(NewRole),
    holiday:push_bid_can_reward(NewRole, ?hd_93042_func_return_exchange),
    {ok, NewRole}.

-spec ready(#role{}) -> ok.
ready(Role = #role{}) ->
    holiday_return_new_red_packet:push_red_packet(Role),
    {ok, Role}.

%% @doc 零点刷新
-spec zero_flush(#role{}) -> #role{}.
zero_flush(Role = #role{id = RoleId, lev = Lev, m_holiday_return_new = MHolidayReturnNew = #m_holiday_return_new{period = OldPeriod}}) ->
    NewRole = #role{m_holiday_return_new = #m_holiday_return_new{get_red_count = GetRedCount}} =
              case check_open(Role) of
                  {ok, _} -> %% 当前正在开启中
                      activity_self:set_activity(?activity_icon_holiday_return_new, ?activity_status_start, []),
                      NRole = Role#role{m_holiday_return_new = MHolidayReturnNew#m_holiday_return_new{get_red_count = 0, exchange_day_list = [], red_packet_info = []}},
                      NRole1 = add_login_day(NRole),
                      push(NRole1),
                      NRole1;
                  _ ->
                      {Period, StartTime, EndTime} = calc_period(Role),
                      if
                          Period =:= 0 -> %% 活动未开启
                              activity_self:set_activity(?activity_icon_holiday_return_new, ?activity_status_end, []),
                              OldList = sys_env:get(return_role_list, []),
                              sys_env:save(return_role_list, OldList -- [RoleId]),      %% 从回归玩家列表中删除
                              NRole = Role#role{m_holiday_return_new = MHolidayReturnNew#m_holiday_return_new{get_red_count = 0, exchange_day_list = [], red_packet_info = []}},        %% 红包和兑换活动是全服都开，无论有无回归都要清掉
                              NRole1 = item_reward_mail(NRole),
                              NRole2 = item_reward_mail2(NRole1),
                              NRole2;
                          OldPeriod =/= Period -> %% 换期
                              activity_self:set_activity(?activity_icon_holiday_return_new, ?activity_status_start, []),
                              NRole = Role#role{m_holiday_return_new = MHolidayReturnNew#m_holiday_return_new{period = Period ,start_time = StartTime,
                                  end_time = EndTime, gift_status = 0, sign_list = [], quest_list = [], exchange_day_list = [], exchange_buy_list = [],
                                  free_draw_count = 0, draw_count = 0, draw_info = [], draw_type_info = [], must_not = [], get_red_count = 0, red_packet_info = [], get_red_info = [], ext = []}},
                              NRole1 = add_login_day(NRole),
                              NRole2 = var:set_var(NRole1, acc, ?var_holiday_return_new_first_charge, ?false),
                              NRole3 = item_reward_mail(NRole2),
                              NRole4 = item_reward_mail2(NRole3),
                              OldList = sys_env:get(return_role_list, []),
                              log:save(return_new_login, {NRole4, util:fbin(?T("等级:~w"), [Lev])}),
                              sys_env:save(return_role_list, [RoleId | OldList]),      %% 加入回归玩家列表
                              NRole4;
                          true -> %% 当前正在开启中
                              activity_self:set_activity(?activity_icon_holiday_return_new, ?activity_status_start, []),
                              NRole = Role#role{m_holiday_return_new = MHolidayReturnNew#m_holiday_return_new{get_red_count = 0, exchange_day_list = [], red_packet_info = []}},
                              NRole1 = add_login_day(NRole),
                              NRole1
                      end
              end,
    LimitCount = holiday_return_new_data:get_const(max_day_get_num),
    sys_conn:pack_send(27912, {0, ?T(""), GetRedCount, LimitCount}),     %% 0点更新时关闭红包入口，直至下一次有可领红包
    set_day_count(RoleId, 0),   %% 清空每日已获取的兑换道具数量
    set_type_list(RoleId, pk, []),  %% 清空每日pk对手列表
    set_type_list(RoleId, endless, []), %% 清空每日雇佣英雄所属好友列表
    holiday:push_bid_can_reward(NewRole, ?hd_93042_func_return_exchange),
    push(NewRole),
    {ok, NewRole}.

%% 邮件返还活动道具
item_reward_mail(Role = #role{}) ->
    [{DramItemId, _}] = holiday_return_new_data:get_const(draw_item_cost),
    {_, DrawItemNum} = package:count(by_base_id, DramItemId, Role#role.p_bag),
    RedItemId = holiday_return_new_data:get_const(red_item_id),
    {_, RedItemNum} = package:count(by_base_id, RedItemId, Role#role.p_bag),
    NRole1 =
    case DrawItemNum > 0 of
        true ->
            Expend1 = [{DramItemId, DrawItemNum}],
            Loss1 = format:val_to_loss(Expend1, holiday_return_new_item_reward),
            case role_gain:do(Role, Loss1) of
                {ok, NNRole1} ->
                    log:log_gain(Loss1, Role, NNRole1, ?LS("新版回归活动-英雄祈愿道具返还"), util:fbin(?LS("[{道具id,数量}]:~w"), [Expend1])),
                    [{ValueId1, ValueNum1}] = holiday_return_new_data:get_const(draw_item_reward_value),
                    RewardList1 = [{ValueId1, ValueNum1 * DrawItemNum}],
                    {Assets1, Items1} = format:split_assets_items(RewardList1),
                    {ok, NNRole2} = mail:add(NNRole1, {util:fbin(?T("英雄祈愿道具返还"), []), color:msg(?T("亲爱的冒险者大人：\n这是您在~ts活动尚未使用的活动道具，已兑换成相应比例补偿，请查收"), [{green, ?T("英雄祈愿")}]), Assets1, Items1, ?LS("英雄祈愿道具返还"), ?day_s + date:unixtime()}),
                    NNRole2;
                _ ->
                    Role
            end;
        _ ->
            Role
    end,
    NRole2 =
        case RedItemNum > 0 of
            true ->
                Expend2 = [{RedItemId, RedItemNum}],
                Loss2 = format:val_to_loss(Expend2, holiday_return_new_item_reward),
                case role_gain:do(NRole1, Loss2) of
                    {ok, NNRole3} ->
                        log:log_gain(Loss2, NRole1, NNRole3, ?LS("新版回归活动-回归红包道具返还"), util:fbin(?LS("[{道具id,数量}]:~w"), [Expend2])),
                        [{ValueId2, ValueNum2}] = holiday_return_new_data:get_const(red_item_value),
                        RewardList2 = [{ValueId2, ValueNum2 * RedItemNum}],
                        {Assets, Items} = format:split_assets_items(RewardList2),
                        {ok, NNRole4} = mail:add(NNRole3, {util:fbin(?T("回归红包道具返还"), []), color:msg(?T("亲爱的冒险者大人：\n这是您在~ts活动尚未使用的活动道具，已兑换成相应比例补偿，请查收"), [{green, ?T("回归红包")}]), Assets, Items, ?LS("回归红包道具返还"), ?day_s + date:unixtime()}),
                        NNRole4;
                    _ ->
                        NRole1
                end;
            _ ->
                NRole1
        end,
    NRole2.

item_reward_mail2(Role = #role{}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3042_func_return_exchange, ?hd_93042_func_return_exchange, ?hd_993042_func_return_exchange]) of
        #holiday{} ->
            Role;
        _  ->
            ItemId = holiday_return_new_data:get_const(exchange_item_id),
            {_, ItemNum} = package:count(by_base_id, ItemId, Role#role.p_bag),
            case ItemNum > 0 of
                true ->
                    Expend = [{ItemId, ItemNum}],
                    Loss1 = format:val_to_loss(Expend, holiday_return_new_item_reward),
                    case role_gain:do(Role, Loss1) of
                        {ok, NNRole1} ->
                            log:log_gain(Loss1, Role, NNRole1, ?LS("新版回归活动-友谊商城道具返还"), util:fbin(?LS("[{道具id,数量}]:~w"), [Expend])),
                            [{ValueId, ValueNum}] = holiday_return_new_data:get_const(exchange_item_value),
                            RewardList = [{ValueId, ValueNum * ItemNum}],
                            {Assets1, Items1} = format:split_assets_items(RewardList),
                            {ok, NNRole2} = mail:add(NNRole1, {util:fbin(?T("友谊商城道具返还"), []), color:msg(?T("亲爱的冒险者大人：\n这是您在~ts活动尚未使用的活动道具，已兑换成相应比例补偿，请查收"), [{green, ?T("友谊商城")}]), Assets1, Items1, ?LS("友谊商城道具返还"), ?day_s + date:unixtime()}),
                            NNRole2;
                        _ ->
                            Role
                    end;
                _ ->
                    Role
            end
    end.

%% 回归期间首次充值日志上报
return_first_charge_log(Role = #role{}, #{money:=Money, package_id:=PackageId, package_name:=PackageName}) ->
    case check_open(Role) of
        {ok, _} ->
            case var:get_var(Role, acc, ?var_holiday_return_new_first_charge, ?false) of
                ?false ->
                    NRole = var:set_var(Role, acc, ?var_holiday_return_new_first_charge, ?true),
                    log:save(return_new_charge, {NRole, util:fbin(?T("金额：~w, 充值id：~w, 充值档位名称：~ts"), [Money, PackageId, PackageName])}),
                    NRole;
                _ ->
                    Role
            end;
        _ ->
            Role
    end.

%% 增加签到状态天数
add_login_day(Role = #role{m_holiday_return_new = MH = #m_holiday_return_new{period = Period, sign_list = SignList}}) ->
    MaxSign = case SignList of
                  [_ | _] ->
                      lists:max([Day || {Day, _} <- SignList]);
                  _ ->
                      0
              end,
    MaxDay = lists:max(holiday_return_new_data:max_day(Period)),
    NewRole = case var:get_var(Role, day, ?var_day_hd_return_new_login, ?false) of
                  ?false when MaxSign < MaxDay ->
                      NewDay = MaxSign + 1,
                      NewSignList = lists:keystore(NewDay, 1, SignList, {NewDay, ?holiday_return_new_award_status_act}),
                      NRole = Role#role{m_holiday_return_new = MH#m_holiday_return_new{sign_list = NewSignList}},
                      NRole1 = var:set_var(NRole, day, ?var_day_hd_return_new_login, ?true),
                      NRole1;
                  _ ->
                      Role
              end,
    NewRole.

%% @doc 签到基础信息
-spec push_sign_info(#role{}) -> ok.
push_sign_info(#role{m_holiday_return_new = #m_holiday_return_new{end_time = EndTime, sign_list = SignList}}) ->
    sys_conn:pack_send(27908, {EndTime, SignList}),
    ok.

%% @doc 领取回归签到奖励
-spec take_sign_award(#role{}, integer()) -> {ok, #role{}} | {false, binary()}.
take_sign_award(Role = #role{m_holiday_return_new = #m_holiday_return_new{sign_list = SignList}}, Day) ->
    case check_open(Role) of
        {ok, Period} ->
            case lists:keyfind(Day, 1, SignList) of
                {Day, ?holiday_return_new_award_status_act} ->
                    Award = holiday_return_new_data:get_sign_award({Period, Day}),
                    Gain = format:val_to_gain(Award, retrun_new_sign),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole = #role{m_holiday_return_new = MHolidayReturnNew}} ->
                            log:log_gain(Gain, Role, NRole, ?LS("新版回归活动_回归签到"), util:fbin("天数：~w", [Day])),
                            NewSignList = lists:keystore(Day, 1, SignList, {Day, ?holiday_return_new_award_status_gain}),
                            NewRole = NRole#role{m_holiday_return_new = MHolidayReturnNew#m_holiday_return_new{sign_list = NewSignList}},
                            push_sign_info(NewRole),
                            {ok, NewRole};
                        _ ->
                            ?ERR("【~ts】玩家领取新版回归活动_回归签到时失败", [Role#role.name]),
                            {ok, Role}
                    end;
                {Day, ?holiday_return_new_award_status_gain} ->
                    {false, ?T("奖励已领取")};
                _ ->
                    {false, ?T("奖励不可领取")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 推送基础数据
-spec push(#role{}) -> ok.
push(Role = #role{m_holiday_return_new = #m_holiday_return_new{start_time = StartTime}}) ->
    case check_open(Role) of
        {ok, Period} ->
            OpenDay = date:day_diff(date:unixtime(), StartTime) + 1,
            sys_conn:pack_send(27902, {Period, OpenDay, ?true}),
            ok;
        _ ->
            sys_conn:pack_send(27902, {0, 0, ?false}),
            ok
    end.

%% @doc 推送基础数据
-spec push_gift_info(#role{}) -> ok.
push_gift_info(Role = #role{m_holiday_return_new = #m_holiday_return_new{gift_status = Status, end_time = EndTime}}) ->
    case check_open(Role) of
        {ok, _} ->
            sys_conn:pack_send(27900, {Status, EndTime}),
            ok;
        _ ->
            ok
    end.

%% @doc 领取回归礼包
-spec take_return_gift(#role{}) -> {ok, #role{}} | {false, binary()}.
take_return_gift(Role = #role{m_holiday_return_new = #m_holiday_return_new{gift_status = Status, end_time = EndTime}}) ->
    case check_open(Role) of
        {ok, Period} ->
            case Status =:= ?false of
                true ->
                    case holiday_return_new_data:get_return_gift(Period) of
                        Reward = [_ | _] ->
                            Gain = format:val_to_gain(Reward, retrun_new_gift),
                            case role_gain:do_notice(Role, Gain) of
                                {ok, NRole = #role{m_holiday_return_new = MHolidayReturnNew}} ->
                                    log:log_gain(Gain, Role, NRole, ?LS("新版回归活动_回归礼包"), util:fbin("", [])),
                                    NewRole = NRole#role{m_holiday_return_new = MHolidayReturnNew#m_holiday_return_new{gift_status = ?true}},
                                    push_gift_info(NewRole),
                                    {ok, NewRole};
                                _ ->
                                    ?ERR("【~ts】玩家领取新版回归活动_回归礼包时失败", [Role#role.name]),
                                    {ok, Role}
                            end;
                        _ ->
                            {false, ?T("领取失败")}
                    end;
                _ ->
                    {false, ?T("奖励已领取")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 获取杂货铺基本信息
-spec get_exchange_info(#role{}) -> ok.
get_exchange_info(Role = #role{id = RoleId, m_holiday_return_new = #m_holiday_return_new{exchange_day_list = DayList, exchange_buy_list = BuyList}}) ->
    Period = calc_period2(Role),
    case holiday_lib:get_open_holiday(Role, [?hd_3042_func_return_exchange, ?hd_93042_func_return_exchange, ?hd_993042_func_return_exchange]) of
        #holiday{end_time = EndTime} ->
            Fun = fun(Id, Acc) ->
                Val1 = list_util:keyfind(Id, DayList, 0),
                Val2 = list_util:keyfind(Id, BuyList, 0),
                [{Id, Val1, Val2} | Acc]
                  end,
            GetCount = get_day_count(RoleId),
            LimitCount = holiday_return_new_data:get_const(exchange_item_day_limit_num),
            PushList = lists:foldl(Fun, [], holiday_return_new_data:list(Period)),
            sys_conn:pack_send(27914, {EndTime, GetCount, LimitCount, PushList}),
            ok;
        _ ->
            ok
    end.

%% @doc 杂货铺 兑换
-spec take_exchange(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
take_exchange(Role = #role{m_holiday_return_new = MHolidayReturn = #m_holiday_return_new{exchange_day_list = DayList, exchange_buy_list = BuyList}}, Id) ->
    Period = calc_period2(Role),
    case holiday_lib:get_open_holiday(Role, [?hd_3042_func_return_exchange, ?hd_93042_func_return_exchange, ?hd_993042_func_return_exchange]) of
        #holiday{} ->
            case holiday_return_new_data:get_buy_info({Period, Id}) of
                {Expend, Award} ->
                    case holiday_return_new_data:get_limit_info({Period, Id}) of
                        {Limit1, Limit2} ->
                            Val1 = list_util:keyfind(Id, DayList, 0),
                            Val2 = list_util:keyfind(Id, BuyList, 0),

                            if
                                Limit1 > 0, Val1 >= Limit1-> {false, ?T("今日购买已达上限")};
                                Limit2 > 0, Val2 >= Limit2-> {false, ?T("商品购买已达上限")};
                                true ->
                                    Loss = format:val_to_loss(Expend, holiday_return_new_exchange_expend),
                                    Gain = format:val_to_gain(Award, holiday_return_new_exchange_gain),
                                    case role_gain:do_notice(Role, Loss ++ Gain) of
                                        {ok, NRole} ->
                                            log:log_gain(Loss ++ Gain, Role, NRole, ?LS("新版回归活动_兑换商店"), util:fbin(?T("兑换id:~w"), [Id])),
                                            NDayList = util:if_true(Limit1 == 0, DayList, lists:keystore(Id, 1, DayList, {Id, Val1 + 1})),
                                            NBuyList = util:if_true(Limit2 == 0, BuyList, lists:keystore(Id, 1, BuyList, {Id, Val2 + 1})),
                                            NewRole = NRole#role{m_holiday_return_new = MHolidayReturn#m_holiday_return_new{exchange_day_list = NDayList, exchange_buy_list = NBuyList}},
                                            get_exchange_info(NewRole),
                                            holiday:push_bid_can_reward(NewRole, ?hd_93042_func_return_exchange),
                                            {ok, NewRole};
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg};
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg}
                                    end

                            end;
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                _ ->
                    {false, ?T("没有该奖励")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 是否回归玩家
is_return(RoleId = {_, SrvId}) ->
    case sys_lib:is_local(RoleId) of
        true->
            do_is_return(RoleId);
        _ ->
            case cluster_lib:call(SrvId, ?MODULE, do_is_return, [RoleId]) of
                Flag when is_integer(Flag) ->
                    Flag;
                _ ->
                    ?false
            end
    end;
is_return(_) ->
    ?false.

do_is_return(RoleId) ->
    OldList = sys_env:get(return_role_list, []),
    case lists:member(RoleId, OldList) of
        true ->
            ?true;
        _ ->
            ?false
    end.

%% 获得今日已获得的兑换道具数量
get_day_count(RoleId) ->
    case ets:lookup(holiday_return_new_exchage_item, RoleId) of
        [{_, Val} | _] ->
            Val;
        _ ->
            0
    end.

%% 更新今日已获得的兑换道具数量
set_day_count(RoleId, Val) ->
    ets:insert(holiday_return_new_exchage_item, {RoleId, Val}).

%% 获得今日已pk或者雇佣过的回归玩家列表
get_type_list(RoleId, Type) ->
    case ets:lookup(holiday_return_new_exchage_item, {RoleId, Type}) of
        [{_, List} | _] ->
            List;
        _ ->
            []
    end.

%% 更新今日已pk或者雇佣过的回归玩家列表
set_type_list(RoleId, Type, List) ->
    ets:insert(holiday_return_new_exchage_item, {{RoleId, Type}, List}).

%% @doc 发送与回归玩家完成任务的奖励
send_return(Role, Args, Type) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3042_func_return_exchange, ?hd_93042_func_return_exchange, ?hd_993042_func_return_exchange]) of
        #holiday{} ->
            send_return_award(Args, Type);
        _ ->
            ok
    end.

send_return_award(TeamMembers, arena_team) ->
    MemList = [MemId || #arena_team_member{id = MemId}<- TeamMembers, is_return(MemId) =:= ?true],
    case length(MemList) of
        0 ->
            ok;
        1 ->    %% 队伍中只有一个回归玩家，则除该玩家外的队员都可获得奖励
            Award = holiday_return_new_data:get_const(arena_team_award),
            Content = ?T("亲爱的冒险者大人，这是您与回归好友共同完成组队竞技场挑战的奖励，请查收！"),
            [send_mail(MemId, Award, Content) || #arena_team_member{id = MemId}<- TeamMembers, is_return(MemId) =:= ?false],
            ok;
        _ ->    %% 队伍中有超过一个回归玩家，则除所有队员都可获得奖励，因为对任一队员都意味着与回归玩家组队了
            Award = holiday_return_new_data:get_const(arena_team_award),
            Content = ?T("亲爱的冒险者大人，这是您与回归好友共同完成组队竞技场挑战的奖励，请查收！"),
            [send_mail(MemId, Award, Content) || #arena_team_member{id = MemId}<- TeamMembers],
            ok
    end;
send_return_award({RoleId, TarRoleId}, pk) ->
    case is_return(TarRoleId) of
        ?true ->
            List = get_type_list(RoleId, pk),
            case lists:member(TarRoleId, List) of
                false ->
                    Award = holiday_return_new_data:get_const(pk_award),
                    Content = ?T("亲爱的冒险者大人，这是您与回归好友完成切磋的奖励，请查收！"),
                    send_mail(RoleId, Award, Content),
                    set_type_list(RoleId, pk, [TarRoleId | List]),
                    ok;
                _ ->
                    ok
            end;
        _ ->
            ok
    end;
send_return_award({RoleId, PosInfo}, endless) ->
    EList = [{Rid,SrvId} || {_Pos, Rid, SrvId, _Id} <- PosInfo,  {Rid,SrvId} =/= RoleId andalso is_return({Rid,SrvId}) =:= ?true],
    case EList of
        [TarRoleId | _] ->
            List = get_type_list(RoleId, endless),
            case lists:member(TarRoleId, List) of
                false ->
                    Award = holiday_return_new_data:get_const(endless_award),
                    Content = ?T("亲爱的冒险者大人，这是您在无尽试炼中使用回归好友英雄助战的奖励，请查收！"),
                    send_mail(RoleId, Award, Content),
                    set_type_list(RoleId, endless, [TarRoleId | List]),
                    ok;
                _ ->
                    ok
            end;
        _ ->
            ok
    end;
send_return_award(_, _) ->
    ok.

send_mail(RoleId, Award, Content) ->
    Val = get_day_count(RoleId),
    LimitVal = holiday_return_new_data:get_const(exchange_item_day_limit_num),
    ItemId = holiday_return_new_data:get_const(exchange_item_id),
    EveVal = list_util:keyfind(ItemId, Award, 0),
    case Val < LimitVal of
        true ->
            NewVal = Val + EveVal,
            NewAward = case NewVal > LimitVal of
                           true ->
                               set_day_count(RoleId, LimitVal),
                               lists:keyreplace(ItemId, 1, Award, {ItemId, LimitVal - Val});
                           _ ->
                               set_day_count(RoleId, NewVal),
                               Award
                       end,
            {Assets, Items} = format:split_assets_items(NewAward),
            Mail = {?T("系统邮件"), Content, Assets, Items, ?LS("系统邮件")},
            mail:send(RoleId, Mail);
        _ ->
            ok
    end.
    

%% @doc 检查是否开启
-spec check_open(#role{}) -> {ok, pos_integer()} | false.
check_open(#role{m_holiday_return_new = #m_holiday_return_new{period = Period, end_time = EndTime}}) ->
    Now = date:unixtime(),
    case Period =/= 0 andalso EndTime > Now of
        true ->
            {ok, Period};
        _ ->
            false
    end.

%% 计算周期（全服玩家）
calc_period2(Role) ->
    Now = date:unixtime(),
    OpenTime = holiday_return_new_data:period_list(),
    case is_open_time2(OpenTime, Now, Role) of
        {true, Period, _, _} ->
            Period;
        _ ->
            0
    end.

is_open_time2([], _Now, _Role) ->
    false;
is_open_time2([{Period, StartTime, EndTime, _} | Other], Now, Role) ->
    Time1 = holiday_role:parse_time(StartTime, Role),
    Time2 = holiday_role:parse_time(EndTime, Role),
    case Now >= Time1 andalso Now =< Time2  of
        true -> {true, Period, Time1, Time2};
        _ ->
            is_open_time2(Other, Now, Role)
    end.

%% 计算活动开启天数
calc_period(Role) ->
    Now = date:unixtime(),
    OpenTime = holiday_return_new_data:period_list(),
    case is_open_time(OpenTime, Now, Role) of
        {true, Period, StartTime, EndTime} ->
            {Period, StartTime, EndTime};
        _ ->
            {0, 0, 0}
    end.

%% 判断是否为开启时间
is_open_time([], _Now, _Role) ->
    false;
is_open_time([{Period, StartTime, EndTime, OpenCond} | Other], Now, Role) ->
    case role_misc:check_open_cond(OpenCond, Role) of
        true ->
            Time1 = holiday_role:parse_time(StartTime, Role),
            Time2 = holiday_role:parse_time(EndTime, Role),
            case Now >= Time1 andalso Now =< Time2  of
                true -> {true, Period, Time1, Time2};
                _ ->
                    is_open_time(Other, Now, Role)
            end;
        _ ->
            is_open_time(Other, Now, Role)
    end.