%%----------------------------------------------------
%% 元素神殿
%%
%% @author yzq
%%----------------------------------------------------
-module(element_temple).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,push_base/1
    ,push_combat_num/1
    ,combat/6
    ,combat_over/4
    ,auto_combat/3
    ,buy_combat_num/1
    ,set_combat_num_timer/1
    ,add_combat_num/1
    ,apply_refresh/1
]).
-include("common.hrl").
-include("role.hrl").
-include("element_temple.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("vip.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("combat.hrl").
-include("unit.hrl").
-include("timer.hrl").
-include("privilege.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("personal_push.hrl").

%% 初始化数据结构
-spec init() -> #m_element_temple{}.
init() -> #m_element_temple{combat_num = element_temple_data:get_const(refresh_number)}.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_element_temple = #m_element_temple{combat_list = CombatList}}) ->
    ElementTemplePassInfo = var:get_var(Role, other, ?var_other_element_temple_pass, [{1, 0}, {2, 0}, {3, 0}, {4, 0}, {5, 0}]),
    Fun = fun({CampId, GuardId}, Acc) ->
        GuardId2 = list_util:keyfind(CampId, CombatList, 0),
        case GuardId2 > GuardId of
            true ->
                [{CampId, GuardId2}|Acc];
            _ ->
                [{CampId, GuardId}|Acc]
        end
    end,
    NElementTemplePassInfo = lists:foldl(Fun, [], ElementTemplePassInfo),
    NRole = var:set_var(Role, other, ?var_other_element_temple_pass, NElementTemplePassInfo),
    {ok, NRole}.


%% 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_element_temple = MElementTemple = #m_element_temple{end_time = EndTime}}) ->
    Now = date:unixtime(),
    NRole = case Now + 10 >= EndTime of  %% 偏移10秒钟防止下面的公式因时间种子不一致导致的结束时间会多几秒的情况
        true ->
            NewEndTime = Now + date:week_next_diff([1], {0,0,0}),
            Role#role{m_element_temple = MElementTemple#m_element_temple{end_time = NewEndTime, combat_list = [], buy_num = 0, privilege_buy_num = 0, privilege_free_num = 0, combat_num = element_temple_data:get_const(refresh_number)}};
        _ ->
            Role#role{m_element_temple = MElementTemple#m_element_temple{buy_num = 0, privilege_buy_num = 0, privilege_free_num = 0, combat_num = element_temple_data:get_const(refresh_number)}}
    end,
    push_base(NRole),
    {ok, NRole}.

%% 推送基本数据
-spec push_base(#role{}) -> ok.
push_base(Role = #role{m_element_temple = #m_element_temple{combat_num = CombatNum, buy_num = BuyNum, combat_list = List, privilege_free_num = PrFreeNum, privilege_buy_num = PrBuyNum}}) ->
    Day = date:day_of_the_week(),
    Now = date:unixtime(),
    TodayEndTime = Now + date:next_diff(0, 0, 0),
    WeekEndTime = Now + date:week_next_diff([1], {0, 0, 0}),
    GroupL = element_temple_mgr:get_group(),
    Fun = fun(CampId, Acc) ->
            {_, GroupId} = list_util:keyfind(CampId, 1, GroupL, {CampId, 0}),
            {_, MaxBossId} = list_util:keyfind(CampId, 1, List, {CampId, 0}),
            OpenDay = element_temple_data:open_day(CampId),
            EndTime = case lists:member(Day, OpenDay) of
                          true -> util:if_true(Day == 6 orelse Day == 7, WeekEndTime, TodayEndTime);
                          _ -> 0
                      end,
            [{CampId, GroupId, MaxBossId, EndTime}|Acc]
        end,
    CliL = lists:foldl(Fun, [], ?element_camp_list),
    IsPrivilege = privilege:is_effect(Role, ?privilege_element_temple),
    NewCombatNum = util:if_true(IsPrivilege, CombatNum + ?element_privilege_free_num - PrFreeNum, CombatNum),
    sys_conn:pack_send(25000, {Day, NewCombatNum, BuyNum, 0, PrBuyNum, CliL}),
    ok.

%% 推送次数更新
-spec push_combat_num(#role{}) -> ok.
push_combat_num(Role = #role{m_element_temple = #m_element_temple{combat_num = CombatNum, buy_num = BuyNum, privilege_free_num = PrFreeNum, privilege_buy_num = PrBuyNum}}) ->
    IsPrivilege = privilege:is_effect(Role, ?privilege_element_temple),
    NewCombatNum = util:if_true(IsPrivilege, CombatNum + ?element_privilege_free_num - PrFreeNum, CombatNum),
    sys_conn:pack_send(25004, {NewCombatNum, BuyNum, PrBuyNum, 0}),
    ok.

%% 战斗发起
-spec combat(#role{}, pos_integer(), pos_integer(), pos_integer(), list(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
combat(Role = #role{lev = Lev, m_element_temple = #m_element_temple{end_time = EndTime}}, Type, GuardId, FormationType, PosInfo, HallowsId) ->
    GroupIdL = element_temple_mgr:get_group(),
    GroupId = list_util:keyfind(Type, GroupIdL),
    FormationSysType = get_formation_sys_type(Type),
    case check_can_combat([num, formation, day_limit, pre, camp_limit], Role, #{type => Type, guard_id => GuardId, group_id => GroupId, pos_info => PosInfo, hallows_id => HallowsId, formation => FormationType, formation_sys_type => FormationSysType}) of
        {false, Msg} -> {false, Msg};
        ok ->
            FormationLev = formation_lib:get_formation_lev(Role, FormationType),
            FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
            AllAddSkills = element_temple_data:add_camp_skill({GroupId, GuardId}),
            AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
            AtkGroup1 = [add_camp_skill(FO, AllAddSkills)  || FO <- AtkGroup0],
            AtkGroup = sprite_tree:gen_fight_object_type(Role, FormationSysType) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup1,
            UnitId = element_temple_data:get_boss({GroupId, GuardId}),
            case unit_data:get(UnitId) of
                #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} ->
                    case unit_monster:gen_fight_objects(Lev,UnitId) of
                        [] -> {false, ?T("怪物配置有问题")};
                        [DefendList | _] ->
                            Args = #{
                                on_role_combat_end => {?MODULE, combat_over, [{Type, GroupId, GuardId, EndTime}]}
                                ,ext_args => [{cli_ext_args, [GroupId]}]
                                ,formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                                ,target_role_name => TarName
                            },
                            case combat_lib:start_combat(Role, ?COMBAT_TYPE_ELEMENT_TEMPLE, AtkGroup, [DefendList], Args) of
                                {ok, _CombatPid} ->
                                    log:save(task, {Role, 0, GroupId * 100 + GuardId, util:fbin(?T("组~w第~w关"), [GroupId, GuardId]), 94, ?LS("元素神殿"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                                    case formation:set_sys_formation(Role, FormationSysType, FormationType, PosInfo, HallowsId) of
                                        {ok, NRole} ->
                                            {ok, NRole};
                                        _ ->
                                            {ok, Role}
                                    end;
                                {false, Msg} ->
                                    {false, Msg};
                                _ ->
                                    {false, ?T("无法发起元素神殿战斗")}
                            end
                    end;
                _ ->
                    {false, ?T("怪物不存在")}
            end
    end.

%% 战斗结束
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role = #role{m_element_temple = MElementTemple = #m_element_temple{combat_num = CombatNum, combat_list = CombatList, end_time = EndTime, privilege_free_num = PrFreeNum}}, #combat_result{result = ?COMBAT_RESULT_WIN}, Combat, {CampType, GroupId, GuardId, OldEndTime}) ->
    Now = date:unixtime(),
    case EndTime =:= OldEndTime of
        true ->
            FirstReward = element_temple_data:first_reward({GroupId, GuardId}),
            NewCombatList = lists:keystore(CampType, 1, CombatList, {CampType, GuardId}),
            IsPrivilege = privilege:is_effect(Role, ?privilege_element_temple),
            Role1 =
                case IsPrivilege andalso PrFreeNum < ?element_privilege_free_num of
                    true ->
                        Role#role{m_element_temple = MElementTemple#m_element_temple{privilege_free_num = PrFreeNum + 1, combat_list = NewCombatList}};
                    _ ->
                        Role#role{m_element_temple = MElementTemple#m_element_temple{combat_num = max(0, CombatNum - 1), combat_list = NewCombatList}}
                end,
            {ok, Role2, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, FirstReward, ?LS("元素圣殿"), util:fbin("元素神殿通关，类型~w，组:~w，关卡:~w", [CampType, GroupId, GuardId])),

            Role2_1 = update_element_temple_pass(Role2, CampType, GuardId),
            Role2_2 = gift_trigger:fire(Role2_1, eletemple_pass, [{?element_type_id, CampType}, {?element_guard_id, GuardId}]),
            Role3 = role_trigger:fire([#evt_element_temple_pass{round = GuardId}, #evt_element_temple_win{}], Role2_2),
            NRole = set_combat_num_timer(Role3),
            case Now >= EndTime of
                true ->   %% 假如在排行榜结算期间，角色上的时间又还没有重置，为了防止角色与管理进程的结算不一致，导致角色用老数据一下子上榜了，所以此处禁止角色上榜
                    skip;
                _ ->
                    rank_listener:handle(element_temple, NRole, 1)
            end,
            push_combat_num(NRole),
            sys_conn:pack_send(25005, {CampType, GroupId, GuardId}),
            log:save(join, {NRole, ?LS("功能玩法"), ?LS("元素神殿")}),
            log:save(task, {NRole, 1, GroupId * 100 + GuardId, util:fbin(?T("组~w第~w关"), [GroupId, GuardId]), 94, ?LS("元素神殿"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
            {ok, NRole, RewardItems};
        _ ->   %% 挑战过程中发生了赛季结算，则只发放奖励，不处理上榜
            FirstReward = element_temple_data:first_reward({GroupId, GuardId}),
            IsPrivilege = privilege:is_effect(Role, ?privilege_element_temple),
            Role1 =
                case IsPrivilege andalso PrFreeNum < ?element_privilege_free_num of
                    true ->
                        Role#role{m_element_temple = MElementTemple#m_element_temple{privilege_free_num = PrFreeNum + 1}};
                    _ ->
                        Role#role{m_element_temple = MElementTemple#m_element_temple{combat_num = max(0, CombatNum - 1)}}
                end,
            {ok, Role2, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, FirstReward, ?LS("元素圣殿"), util:fbin("元素神殿通关，但本赛季已结束，类型~w，组:~w，关卡:~w", [CampType, GroupId, GuardId])),
            Role2_1 = update_element_temple_pass(Role2, CampType, GuardId),
            Role2_2 = gift_trigger:fire(Role2_1, eletemple_pass, [{?element_type_id, CampType}, {?element_guard_id, GuardId}]),
            Role3 = role_trigger:fire([#evt_element_temple_pass{round = GuardId}, #evt_element_temple_win{}], Role2_2),
            NRole = set_combat_num_timer(Role3),
            log:save(task, {NRole, 1, GroupId * 100 + GuardId, util:fbin(?T("组~w第~w关"), [GroupId, GuardId]), 94, ?LS("元素神殿"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
            push_combat_num(NRole),
            {ok, NRole, RewardItems}
    end;
combat_over(Role, _CombatResult, _Combat, {_, GroupId, GuardId, _}) ->
    log:save(join, {Role, ?LS("功能玩法"), ?LS("元素神殿")}),
    log:save(task, {Role, 2, GroupId * 100 + GuardId, util:fbin(?T("组~w第~w关"), [GroupId, GuardId]), 94, ?LS("元素神殿"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
    ok;
combat_over(_, _, _, _) ->
    ok.

%% 刷新变量数据
update_element_temple_pass(Role, CampType, GuardId) ->
    ElementTemplePassInfo = var:get_var(Role, other, ?var_other_element_temple_pass, [{1, 0}, {2, 0}, {3, 0}, {4, 0}, {5, 0}]),
    OldGuardId = list_util:keyfind(CampType, ElementTemplePassInfo, 0),
    case GuardId > OldGuardId of
        true ->
            NElementTemplePassInfo = lists:keystore(CampType, 1, ElementTemplePassInfo, {CampType, GuardId}),
            var:set_var(Role, other, ?var_other_element_temple_pass, NElementTemplePassInfo);
        _ ->
            Role
    end.

%% 扫荡
-spec auto_combat(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
auto_combat(Role = #role{m_element_temple = MElementTemple = #m_element_temple{combat_num = CombatNum, privilege_free_num = PrFreeNum}}, CampType, GuardId) ->
    GroupIdL = element_temple_mgr:get_group(),
    GroupId = list_util:keyfind(CampType, GroupIdL),
    case check_can_combat([num, day_limit, pass], Role, #{type => CampType, guard_id => GuardId}) of
        {false, Msg} -> {false, Msg};
        ok ->
            AutoReward = element_temple_data:auto_reward({GroupId, GuardId}),
            GL = format:val_to_gain(AutoReward, element_temple_reward),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    IsPrivilege = privilege:is_effect(Role, ?privilege_element_temple),
                    Role2 =
                        case IsPrivilege andalso PrFreeNum < ?element_privilege_free_num of
                            true ->
                                Role1#role{m_element_temple = MElementTemple#m_element_temple{privilege_free_num = PrFreeNum + 1}};
                            _ ->
                                Role1#role{m_element_temple = MElementTemple#m_element_temple{combat_num = max(0, CombatNum - 1)}}
                        end,
                    NRole = set_combat_num_timer(Role2),
                    NewRole = role_trigger:fire([#evt_element_temple_win{}], NRole),
                    push_combat_num(NewRole),
                    log:save(join, {Role, ?LS("功能玩法"), ?LS("元素神殿扫荡")}),
                    log:log_gain(GL, Role, NewRole, ?LS("元素神殿"), util:fbin("元素神殿扫荡 类型:~w 关卡:~w 现有次数:~w", [CampType, GuardId, CombatNum - 1])),
                    {ok, NewRole}
             end
    end.

check_can_combat([], _, _) ->
    ok;
check_can_combat([num|Other], Role = #role{m_element_temple = #m_element_temple{combat_num = CombatNum, privilege_free_num = PrFreeNum}}, Cache) ->
    IsPrivilege = privilege:is_effect(Role, ?privilege_element_temple),
    case IsPrivilege andalso PrFreeNum < ?element_privilege_free_num of
        true ->  %% 若有特权次数，则优先使用特权
            check_can_combat(Other, Role, Cache);
        _ ->
            case CombatNum > 0 of
                false ->
                    {false, ?T("挑战次数不足")};
                _ ->
                    check_can_combat(Other, Role, Cache)
            end
    end;
check_can_combat([formation|Other], Role, Cache = #{formation := FormationType, pos_info := PosInfo, hallows_id := HallowsId, formation_sys_type := FormationSysType}) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, FormationSysType) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([day_limit|Other], Role, Cache = #{type := CampType}) ->
    Day = date:day_of_the_week(),
    OpenDay = element_temple_data:open_day(CampType),
    case lists:member(Day, OpenDay) of
        false ->
            {false, ?T("今日无法挑战该神殿")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([pre|Other], Role = #role{m_element_temple = #m_element_temple{combat_list = List}}, Cache = #{type := CampType, guard_id := GuardId}) ->
    {_, MaxPass} = list_util:keyfind(CampType, 1, List, {CampType, 0}),
    case GuardId =:= MaxPass + 1 of
        true ->
            check_can_combat(Other, Role, Cache);
        _ ->
            case MaxPass >= GuardId of
                true ->
                    {false, ?T("本关卡已通关")};
                _ ->
                    {false, ?T("请先通关前置关卡")}
            end
    end;
check_can_combat([pass|Other], Role = #role{m_element_temple = #m_element_temple{combat_list = List}}, Cache = #{type := CampType, guard_id := GuardId}) ->
    {_, MaxPass} = list_util:keyfind(CampType, 1, List, {CampType, 0}),
    case MaxPass >= GuardId andalso MaxPass =/= 0 of
        true ->
            check_can_combat(Other, Role, Cache);
        _ ->
            {false, ?T("该关卡尚未通关")}
    end;
check_can_combat([camp_limit|Other], Role, Cache = #{guard_id := GuardId, group_id := GroupId, pos_info := PosInfo}) ->
    Limit = element_temple_data:get_limit({GroupId, GuardId}),
    PartnerL = [partner_lib:get_partner(Role, PartnerId) || {_, PartnerId} <- PosInfo],
    Fun = fun({CampType, Num}) ->
            L = [P || P = #partner{camp_type = CampTypeT} <- PartnerL, (CampType == 0 orelse CampTypeT == CampType)],
            length(L) >= Num
        end,
    case lists:all(Fun, Limit) of
        true ->
            check_can_combat(Other, Role, Cache);
        _ ->
            {false, ?T("不满足上阵英雄需求")}
    end;
check_can_combat(_Other, _, _) ->
    {false, ?T("暂时无法挑战")}.

get_formation_sys_type(1) -> ?FORMATION_SYS_TYPE_ELEMENT_WATER;
get_formation_sys_type(2) -> ?FORMATION_SYS_TYPE_ELEMENT_FIRE;
get_formation_sys_type(3) -> ?FORMATION_SYS_TYPE_ELEMENT_WIND;
get_formation_sys_type(4) -> ?FORMATION_SYS_TYPE_ELEMENT_LIGHT;
get_formation_sys_type(_) -> ?FORMATION_SYS_TYPE_ELEMENT_DARK.

%% 设置增加次数定时器，若次数发生变化，则先修改次数，再调用此定时器
-spec set_combat_num_timer(#role{}) -> #role{}.
set_combat_num_timer(Role) -> Role. %% 次数更改为0点更新
%%set_combat_num_timer(Role = #role{m_element_temple = MElementTemple = #m_element_temple{combat_num = CombatNum, refresh_num_time = RefTime}}) ->
%%    MaxNum = element_temple_data:get_const(refresh_number),
%%    Now = date:unixtime(),
%%    case CombatNum >= MaxNum of
%%        true ->
%%            case RefTime =/= 0 of
%%                true ->  %% 若是购买后达到了最大值，则去除原定时器
%%                    NRole = Role#role{m_element_temple = MElementTemple#m_element_temple{refresh_num_time = 0}},
%%                    role_timer:del(add_element_temple_num, NRole);
%%                _ ->
%%                    Role
%%            end;
%%        _ ->
%%            NewRefTime = util:if_true(RefTime > 0, RefTime, date:unixtime() + element_temple_data:get_const(refresh_time)),
%%            NRole = Role#role{m_element_temple = MElementTemple#m_element_temple{refresh_num_time = NewRefTime}},
%%            role_timer:set(#timer{id = add_element_temple_num, m = ?MODULE, f = add_combat_num, a = [], timeout = max(5, NewRefTime - Now) * 1000}, NRole)
%%    end.

%% 设置赛季结算定时器
-spec set_refresh_timer(#role{}) -> #role{}.
set_refresh_timer(Role) -> Role.
%%set_refresh_timer(Role = #role{m_element_temple = MElementTemple = #m_element_temple{end_time = EndTime}}) ->
%%    Now = date:unixtime(),
%%    case EndTime =:= 0 of
%%        true ->
%%            NewEndTime = date:unixtime() + date:week_next_diff([1], {0, 0, 0}),
%%            Timer = #timer{id = refresh_element_temple, m = ?MODULE, f = apply_refresh, a = [], timeout = max(3, NewEndTime - Now) * 1000},
%%            NRole = Role#role{m_element_temple = MElementTemple#m_element_temple{end_time = NewEndTime}},
%%            role_timer:set(Timer, NRole);
%%        _ ->
%%            Timer = #timer{id = refresh_element_temple, m = ?MODULE, f = apply_refresh, a = [], timeout = max(3, EndTime - Now) * 1000},
%%            role_timer:set(Timer, Role)
%%    end.

%% 每周重置时间
-spec apply_refresh(#role{}) -> {ok, #role{}}.
apply_refresh(Role = #role{m_element_temple = MElementTemple = #m_element_temple{end_time = EndTime}}) ->
    Now = date:unixtime(),
    case Now >= EndTime of
        true ->
            NewEndTime = Now + date:week_next_diff([1], {0, 0, 0}),
            NRole = Role#role{m_element_temple = MElementTemple#m_element_temple{end_time = NewEndTime, combat_list = []}},
            push_base(NRole),
            {ok, set_refresh_timer(NRole)};
        _ ->
            {ok, set_refresh_timer(Role)}
    end.

%% 增加挑战次数
-spec add_combat_num(#role{}) -> {ok, #role{}}.
add_combat_num(Role = #role{m_element_temple = MElementTemple = #m_element_temple{combat_num = CombatNum, refresh_num_time = RefTime}}) ->
    Now = date:unixtime(),
    Interval = element_temple_data:get_const(refresh_time),
    MaxNum = element_temple_data:get_const(refresh_number),
    AddNum = (Now - RefTime + Interval) div Interval,
    RestTime = (Now - RefTime) rem Interval,
    NewCombatNum = min(MaxNum, CombatNum + AddNum),
    NewRefTime = util:if_true(NewCombatNum >= MaxNum, 0,  Now + Interval - RestTime),
    NRole = Role#role{m_element_temple = MElementTemple#m_element_temple{combat_num = NewCombatNum, refresh_num_time = NewRefTime}},
    push_combat_num(NRole),
    case NewRefTime > 0 of
        true ->
            Timer = #timer{id = add_element_temple_num, m = ?MODULE, f = add_combat_num, a = [], timeout = max(3, NewRefTime - Now) * 1000},
            {ok, role_timer:set(Timer, NRole)};
        _ ->
            {ok, NRole}
    end.

%% @doc 购买挑战次数
-spec buy_combat_num(#role{}) -> {ok, #role{}} | {false, binary()}.
buy_combat_num(Role = #role{m_element_temple = MElementTemple = #m_element_temple{buy_num = BuyNum, combat_num = CombatNum, privilege_buy_num = PrBuyNum}, m_vip = #m_vip{lev = VipLev}}) ->
    case CombatNum >= element_temple_data:get_const(refresh_number) of
        true ->
            {false, ?T("当前挑战次数已满")};
        _ ->
            case element_temple_data:buy_num(BuyNum + 1) of
                #{vip := NeedVipLev} when NeedVipLev > VipLev ->
                    {false, ?T("提升VIP等级可增加购买次数")};
                #{cost := Cost} ->
                    GL = format:val_to_loss([{?assets_gold, Cost}], element_temple),
                    case role_gain:do(Role, GL) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            Role2 = Role1#role{m_element_temple = MElementTemple#m_element_temple{buy_num = BuyNum + 1, combat_num = CombatNum + 1}},
                            NRole = set_combat_num_timer(Role2),
                            push_combat_num(NRole),
                            log:log_gain(GL, Role, NRole, ?LS("元素圣殿"), util:fbin("购买次数num:~w", [BuyNum + 1])),
                            {ok, NRole}
                    end;
                _ ->
                    IsPrivilege = privilege:is_effect(Role, ?privilege_element_temple),
                    case IsPrivilege andalso PrBuyNum < element_temple_data:buy_privilege_max() of
                        true ->
                            NeedGold = element_temple_data:buy_privilege_num(PrBuyNum + 1),
                            GL = format:val_to_loss([{?assets_gold, NeedGold}], element_temple),
                            case role_gain:do(Role, GL) of
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role1} ->
                                    Role2 = Role1#role{m_element_temple = MElementTemple#m_element_temple{privilege_buy_num = PrBuyNum + 1, combat_num = CombatNum + 1}},
                                    NRole = set_combat_num_timer(Role2),
                                    push_combat_num(NRole),
                                    log:log_gain(GL, Role, NRole, ?LS("元素圣殿"), util:fbin("特权购买次数num:~w", [PrBuyNum + 1])),
                                    {ok, NRole}
                            end;
                        _ ->
                            {false, ?T("今天购买次数已用完")}
                    end
            end
    end.

%% 按阵容加成被动技能
add_camp_skill(FO = #fight_object{camp_type = CampType, passive_skills = PassiveSkills}, AllAddSkills) ->
    case lists:keyfind(CampType, 1, AllAddSkills) of
        {_, AddSkillId} ->
            AddPassiveSkills = [skill_data:get_skill(AddSkillId)],
            FO#fight_object{passive_skills = PassiveSkills ++ AddPassiveSkills};
        _ ->
            FO
    end.