%%----------------------------------------------------
%% 位面改版
%%
%% @author linguohui
%%----------------------------------------------------
-module(planes).
-export([
    enter_dun/1
    ,init/0
    ,push/2
    ,push/3
    ,enter_floor/3
    ,zero_flush/1
    ,get_next_update_unixtime/0
    ,get_floor_reward/2
    ,check_formation_pos_info/4
    ,get_formation/1
    ,reply/1
    ,gm_reset/1
    ,gm_reset1/1
    ,planes_check_update_time/1
    ,gm_buff/2
    ,can_skip_combat/1
    ,is_open_holiday/1
    ,get_monster_real_power/2
    ,get_monster_tile/2
    ,get_guard_tile/5
    ,login/1
    ,level_up/3
    ,put_planes_guard_init_power_list/3
    ,repair/1
    ,gm_robot/2
    ,gm_info/3
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("home.hrl").
-include("holiday.hrl").
-include("trigger.hrl").
-include("log.hrl").
-include("var.hrl").
-include("planes.hrl").
-include("sprite.hrl").
-include("star.hrl").

%% gm输出英雄信息
gm_info(#role{m_planes = #m_planes{floor = Floor,floor_list = FloorList}}, Line, Index) ->
    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
        #planes_floor{tile_list = TileList} ->
            case lists:keyfind({Line, Index}, #planes_tile.label, TileList) of
                #planes_tile{ext = [{_FightId, _Ne, _FormationType, _PosInfo, {_HallowsId, _HallowsStep, _HallowsSkill}, Partners, _SpriteLev, _SpriteBreakLev, _Sprites}]} ->
                    [?ERR("英雄名字~ts， 属性~w",[Name, AllAttr]) || #partner{name = Name, all_attr = AllAttr} <- Partners];
                #planes_tile{ext = [{_FightId, _Ne, _Face, _Lev, _FormationType, _PosInfo,
                    {_HallowsId, _HallowsLev, _HallowsSkillLev, _HallowsLookId, _AllLooksIds, _HallowsLucky, _HallowsSeal, _HallowRefine},
                    Partners, _SpriteLev, _SpriteBreakLev, _Sprites, _FaceUpdateTime, _FaceFile}]} ->
                    [?ERR("英雄名字~ts， 属性~w",[Name, AllAttr]) || #partner{name = Name, all_attr = AllAttr} <- Partners];
                _ ->
                    ok
            end;
        _ ->
            ok
    end.

%% 获取指定雇佣机器英雄
gm_robot(Role = #role{m_planes = MPlanes = #m_planes{load_partners_next_id = NextId, load_partners = LoadPartners}}, RobotId) ->
    NewLoadPartner = partner_rand_lib:to_sys_robot(planes_robot_data:get_loan_partner(RobotId), NextId),
    NewNextId = NextId + 1,
    NewPlanes = MPlanes#m_planes{load_partners_next_id = NewNextId, load_partners = [NewLoadPartner | LoadPartners]},
    NRole = Role#role{m_planes = NewPlanes},
    {ok, NRole}.

%%指定遗物
gm_buff(Role = #role{m_planes = Planes = #m_planes{buffs = Buffs}}, BuffId) ->
    NewBuffs = [BuffId | Buffs],
    NewPlanes = Planes#m_planes{buffs = NewBuffs},
    NewRole = Role#role{m_planes = NewPlanes},
    {ok, NewRole}.

%%gm重置
gm_reset(Role = #role{m_planes = Planes}) ->
    Now = date:unixtime(),
    NewPlanes = Planes#m_planes{floor = 0, floor_list = [], update_time = Now, partners_hp_radio = [], reward_list = [], is_spar = ?false,
        buffs = [], buffs_ext = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}},
    NewRole = Role#role{m_planes = NewPlanes},
    push(NewRole, 28603),
    NewRole.

%%gm重置
gm_reset1(Role = #role{}) ->
    Now = date:unixtime(),
    Planes = #m_planes{floor = 0, floor_list = [], update_time = Now, partners_hp_radio = [], is_pass = ?false, session_ids = [], is_spar = ?false,
        buffs = [], buffs_ext = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}, reward_list = []},
    NewRole = Role#role{m_planes = Planes},
    push(NewRole, 28603),
    NewRole.

%% @doc 手动重置一次位面 因为地图事件减少 2020 3.11
%%repair() ->
%%    role_group:apply(world, {?MODULE, repair, []}).
repair(Role = #role{name = Name, id = Id, m_planes = Planes = #m_planes{floor = Floor}}) ->
    Flag = var:get_var(Role, other, ?var_other_planes_repair, ?false),
    NewRole2 =
        case Flag =:= ?false of
            true ->
                case Floor =:= 0 of
                    true ->
                        Now = date:unixtime(),
                        NewRole = var:set_var(Role, other, ?var_other_planes_repair, Now),
                        ?INFO("位面重置, 无需重置玩家名字~ts， Id:~w ", [Name, Id]),
                        NewRole;
                    _ ->
                        Now = date:unixtime(),
                        NewPlanes = Planes#m_planes{floor = 0, floor_list = [], update_time = Now, partners_hp_radio = [], reward_list = [],
                            buffs = [], buffs_ext = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}, is_spar = ?false},
                        NewRole = Role#role{m_planes = NewPlanes},
                        NewRole1 = var:set_var(NewRole, other, ?var_other_planes_repair, Now),
                        ?INFO("位面重置玩家名字~ts， Id:~w ", [Name, Id]),
                        NewRole1
                end;
            _ ->
                Role
        end,
    push(NewRole2, 28603),
    {ok, NewRole2}.

%% @doc 数据初始化
-spec init() -> #m_planes{}.
init() ->
    UnixTime = date:unixtime(),
    #m_planes{update_time = UnixTime}.

%% @doc 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    NewRole = get_init_item(Role),
    {ok, NewRole1} = repair(NewRole),
    {ok, NewRole1}.

%% @doc 升级触发
-spec level_up(#role{}, pos_integer(), pos_integer()) -> #role{}.
level_up(Role, Lev, OldLev) when Lev >= 30 andalso OldLev < 30 ->
    Now = date:unixtime(),
    case Now =< 1582214400 of
        true ->
            NewRole = get_init_item(Role),
            NewRole;
        _ ->
            NewRole = var:set_var(Role, other, ?var_other_planes_init_item, Now),
            NewRole
    end;
level_up(Role, _Lev, _OldLev) ->
    Role.

%% @doc 得到是否可以进入位面和上一次重置时间戳
-spec planes_check_update_time(#role{}) -> {ok, pos_integer()} | {false, pos_integer()}.
planes_check_update_time(Role) ->
    LastTime = get_last_update_time(),
    case check_enter_dun_cond([lev], Role) of
        ok ->
            {ok, LastTime};
        _ ->
            {false, LastTime}
    end.

%% @doc 0点刷新位面
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_planes = Planes = #m_planes{update_time = LastTime, floor = Floor}}) ->
    case check_update_time(LastTime) of
        ok ->
            Now = date:unixtime(),
            NewPlanes = Planes#m_planes{floor = 0, floor_list = [], update_time = Now, partners_hp_radio = [], reward_list = [],
                buffs = [], buffs_ext = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}, is_spar = ?false},
            NewRole = Role#role{m_planes = NewPlanes},
            push(NewRole, 28603),
            NewRole1 =
                case Floor > 0 of
                    true ->
                        {ok, MailRole} = mail:add(NewRole, {?T("位面征战重置通知"),
                            ?T("尊敬的冒险者，位面征战玩法已重置，大量征战勋章和英雄碎片等你来获取！"),
                            [], [], ?mail_secret_planes, ?day_s + date:unixtime()}),
                        MailRole;
                    _ ->
                        NewRole
                end,
            NewRole2 = var:set_var(NewRole1, other, ?var_other_planes_last_update_time, LastTime),
            {ok, NewRole2};
        _ ->
            push(Role, 28603),
            {ok, Role}
    end.

%% @doc 推送基本信息
-spec push(#role{}, pos_integer()) -> ok.
push(Role = #role{m_home = #m_home{look_id = LookId, look_list = LookList}}, Code = 28602) ->
    NextUpdateUnixTime = get_next_update_unixtime(),
    IsHoliday = is_open_holiday(Role),
    sys_conn:pack_send(Code, {NextUpdateUnixTime, LookId, LookList, IsHoliday}),
    ok;
push(Role = #role{}, Code = 28602) ->
    NextUpdateUnixTime = get_next_update_unixtime(),
    IsHoliday = is_open_holiday(Role),
    sys_conn:pack_send(Code, {NextUpdateUnixTime, 0, [], IsHoliday}),
    ok;
push(#role{m_planes = #m_planes{floor = Floor, floor_list = FloorList}}, Code = 28603) ->
    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
        #planes_floor{tile_list = TileList, map_id = MapId, index = Index, line = Line, is_reward = IsReward, is_can_reward = IsCanReward} ->
            sys_conn:pack_send(Code, {Floor, Line, Index, MapId, TileList, IsCanReward, IsReward});
        _ ->
            sys_conn:pack_send(Code, {Floor, 0, 0, 0, [], ?false, ?false})
    end,
    ok;
push(#role{partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = #m_planes{load_partners = LoadPartnerList, partners_hp_radio = PartnerHpRadio}}, Code = 28613) ->
    PushList1 = push_28613_load(LoadPartnerList, PartnerHpRadio, []),
    {LimitLev, LimitStar, LimitBreak} = ?planes_filter_condition,
    PushList2 = push_28613_own(PartnerList, PartnerHpRadio, LimitLev, LimitStar, LimitBreak, []),
    PushList3 = PushList1 ++ PushList2,
    sys_conn:pack_send(Code, {PushList3}),
    ok;
push(#role{m_planes = #m_planes{buffs = Buffs}}, Code = 28620) ->
    sys_conn:pack_send(Code, {Buffs}),
    ok;
push(#role{m_planes = #m_planes{reward_list = RewardList}}, Code = 28625) ->
    sys_conn:pack_send(Code, {RewardList}),
    ok;
push(_, Code) ->
    ?ERR("协议发送错误~w",[Code]),
    ok.

%% @doc 推送基本信息
-spec push(#role{}, pos_integer(), tuple() | list()) -> ok.
push(#role{m_planes = #m_planes{floor = Floor, floor_list = FloorList}}, Code = 28606, ChangeTileList) ->
    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
        #planes_floor{line = Line, index = Index} ->
            sys_conn:pack_send(Code, {Floor, Line, Index, ChangeTileList});
        _ ->
            sys_conn:pack_send(Code, {Floor, 0, 0, []})
    end,
    ok;
push(#role{m_planes = #m_planes{buffs = Buffs0, formation = {_, PosInfo, _}, load_partners = LoadPartners, buffs_ext = BuffsExt, floor = Floor, is_spar = IsSpar},
    partner_bag = #partner_bag{partner_list = PartnerList}}, Code = 28607,
    {Rid, SrvId, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, StrengthRadio, FaceUpdateTime, FaceFile}) ->
    PushPartners = get_formation_partner(PosInfo, PartnerList, LoadPartners, []),
    Buffs = filter_same_group_buff(Buffs0),
    PushPartners1= calc_buff_power(Buffs, PushPartners, BuffsExt, Floor, []),
    PushBuffs = get_push_buffs(Buffs, Floor, []),
    PushPower = lists:sum([PPower || #partner{power = PPower} <- PushPartners1]),
    PushPower2 = lists:sum([PPower2 || #planes_load_partner{power = PPower2} <- PushPartners1]),
    sys_conn:pack_send(Code, {PushPower + PushPower2, PushBuffs, Rid, SrvId, Name, Face, Lev, ExpendPower, FormationType,
        PList, Sprites, HallowsId, SpriteLev, StrengthRadio, FaceUpdateTime, FaceFile, IsSpar}),
    ok;
push(#role{}, Code = 28608, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28609, PushList) ->
    PushList1 = push_28609(PushList, []),
    sys_conn:pack_send(Code, {PushList1}),
    ok;
push(#role{partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = #m_planes{buffs = Buffs0, load_partners = LoadPartners, buffs_ext = BuffsExt, floor = Floor}},
    Code = 28610, PushIds) ->
    PushPartners = get_28610_partners(PartnerList, LoadPartners, PushIds, []),
    Buffs = filter_same_group_buff(Buffs0),
    PushPartners1 = calc_buff_power(Buffs, PushPartners, BuffsExt, Floor, []),
    PushPower1 = lists:sum([PPower1 || #partner{power = PPower1} <- PushPartners1]),
    PushPower2 = lists:sum([PPower2 || #planes_load_partner{power = PPower2} <- PushPartners1]),
    sys_conn:pack_send(Code, {PushPower1 + PushPower2}),
    ok;
push(#role{}, Code = 28614, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28615, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28621, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28622, {Label, AllLoadPartnerList}) ->
    ClientAllLoadPartnerList = client_28622(AllLoadPartnerList, []),
    sys_conn:pack_send(Code, {Label, ClientAllLoadPartnerList}),
    ok;
push(#role{m_planes = #m_planes{load_partners = LoadPartners}}, Code = 28623, Pos) ->
    LoadPartner1 =
        case lists:keyfind(Pos, #planes_load_partner.pos, LoadPartners) of
            LoadPartner = #planes_load_partner{all_attr = AllAttr} ->
                LoadPartner#planes_load_partner{base_attr = AllAttr};
            _ ->
                #planes_load_partner{}
        end,
    [Data] = client_28622([LoadPartner1], []),
    sys_conn:pack_send(Code, {Data}),
    ok;
push(#role{}, Code = 28624, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_, Code, _) ->
    ?ERR("协议发送错误~w",[Code]),
    ok.

%% @doc 进入副本
-spec enter_dun(#role{}) -> {ok, #role{}} | {false, string()}.
enter_dun(Role = #role{m_planes = Planes = #m_planes{floor = 0, floor_list = FloorList}, max_power = MaxPower}) ->
    case check_enter_dun_cond([lev], Role) of
        %%可以进入副本 并且没有格子事件
        ok when FloorList =:= [] ->
            %%先记录最大战力 生成地图时要用
            NewPlanes = Planes#m_planes{dun_power = MaxPower},
            NewRole = Role#role{m_planes = NewPlanes},
            case create_floor(NewRole, 1, ?planes_difficulty_normal) of
                NewRole1 = #role{} ->
                    %%检查是否有对话
                    NewRole2 = session(NewRole1, {1, 1}),
                    NewRole3 = planes_war_order:init_war_order(NewRole2),
                    NewRole4 = var:set_var(NewRole3, other, ?var_other_planes_drama, ?true),
                    NewRole5 = get_init_item(NewRole4),
                    log:save(join, {NewRole5, ?LS("新版位面"), util:fbin(?LS("进入新版位面~w层数难度~w"), [1, ?planes_difficulty_normal])}),
                    log:save(join, {NewRole5, ?LS("新版位面"), util:fbin(?LS("完成~w层-~w行-~w"), [1, 1, ?planes_difficulty_normal]), 1, MaxPower}),
                    {ok, NewRole5};
                {false, Reason} ->
                    {false, Reason}
            end;
        ok ->
            {false, ?T("数据异常")};
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("进入失败")}
    end;
enter_dun(Role = #role{m_planes = #m_planes{floor = Floor, floor_list = FloorList}}) ->
    %%可以进入副本
    case check_enter_dun_cond([lev], Role) of
        ok ->
            case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
                #planes_floor{} ->
                    NewRole = session(Role, {1, Floor}),
                    NewRole1 = planes_war_order:init_war_order(NewRole),
                    NewRole2 = get_init_item(NewRole1),
                    {ok, NewRole2};
                _ ->
                    {false, ?T("没有该层的数据")}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("进入失败")}
    end;
enter_dun(_) ->
    {false, ?T("不能进入该副本")}.

%% @doc 进入下一层
-spec enter_floor(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, string()}.
enter_floor(#role{m_planes = #m_planes{floor = 0}}, _Floor, _Difficulty) ->
    {false, ?T("当前没有选择副本")};
enter_floor(Role, Floor, Difficulty) ->
    case check_enter_floor([lev, floor, reward, treasure, tower], Floor, Difficulty, Role) of
        ok ->
            case create_floor(Role, Floor, Difficulty) of
                NewRole = #role{max_power = MaxPower} ->
                    NewRole1 = session(NewRole, {1, Floor}),
                    log:save(join, {NewRole1, ?LS("新版位面"), util:fbin(?LS("进入新版位面~w层数难度~w"), [Floor, Difficulty])}),
                    log:save(join, {NewRole1, ?LS("新版位面"), util:fbin(?LS("完成~w层-~w行-~w"), [Floor, 1, Difficulty]), 1, MaxPower}),
                    {ok, NewRole1};
                {false, Reason} ->
                    {false, Reason}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 得到下一次刷新时间戳
-spec get_next_update_unixtime() -> integer().
get_next_update_unixtime() ->
    StartUnixTime = date:datetime_to_seconds(?planes_start_unixtime),
    Now = date:unixtime(),
    case StartUnixTime < Now of
        true ->
            UpdateDay = ?planes_update_day,
            DiffDay = date:day_diff(StartUnixTime, Now),
            LastUpdateDay = DiffDay rem UpdateDay,
            NextUpdateTime =
                case LastUpdateDay > 0 of
                    true ->
                        AddDay = max(0, UpdateDay - LastUpdateDay),
                        date:unixtime({zero, Now + AddDay * ?day_s});
                    _ ->
                        TodayZero = date:unixtime({zero, Now}),
                        case Now > TodayZero of
                            true ->
                                date:unixtime({zero, Now + UpdateDay * ?day_s});
                            _ ->
                                TodayZero
                        end
                end,
            NextUpdateTime;
        _ ->
            0
    end.

%% @doc 获得该层通关奖励
-spec get_floor_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
get_floor_reward(Role = #role{lev = Lev, m_planes = Planes = #m_planes{floor = Floor, floor_list = FloorList, reward_list = OldRewardList}}, Floor) ->
    case check_floor_reward(Floor, FloorList, Lev) of
        {ok, RewardList, PlanesFloor} ->
            Gain = format:val_to_gain(RewardList, planes),
            case role_gain:do_notice(Role, Gain) of
                {ok, GainRole} ->
                    NewPlanesFloor = #planes_floor{floor = Floor1} = PlanesFloor#planes_floor{is_reward = ?true},
                    NewFloorList = lists:keyreplace(Floor1, #planes_floor.floor, FloorList, NewPlanesFloor),

                    MaxFloor = ?planes_max_floor,
                    NewRewardList = item_lib:merge(OldRewardList, RewardList),
                    NewPlanes =
                        case Floor =:= MaxFloor of
                            true ->

                                Planes#m_planes{floor_list = NewFloorList, is_pass = ?true, reward_list = NewRewardList};
                            _ ->
                                Planes#m_planes{floor_list = NewFloorList, reward_list = NewRewardList}
                        end,
                    NewRole = GainRole#role{m_planes = NewPlanes},
                    log:log_gain(Gain, Role, GainRole, ?LS("位面探险"), ?LS("层数通关奖励")),
                    push(NewRole, 28603),
                    push(NewRole, 28625),
                    {ok, NewRole};
                _ ->
                    {false, ?T("获得首通奖励失败")}
            end;
        {false, Reason} ->
            {false, Reason}
    end;
get_floor_reward(_Role, _Floor) ->
    {false, ?T("不能领取该层的奖励")}.

%% @doc 检查位置阵法信息
-spec check_formation_pos_info(#role{}, FormationType::pos_integer(), list(), pos_integer()) -> {ok, list()} | {false, binary()}.
check_formation_pos_info(Role = #role{m_formation = #m_formation{list = List}}, FormationType, PosInfo, HallowsId) ->
    case lists:member(FormationType, List) of
        false ->
            {false, ?T("相关阵法不存在或未激活")};
        _ ->
            case hallows:get_hallows(Role, HallowsId) of
                false when HallowsId =/= 0 ->
                    {false, ?T("未激活该圣器")};
                _ ->
                    check_formation_pos_info_(PosInfo, Role, [], [])
            end
    end.

%% @doc 得到战斗事件自己方的阵容
-spec get_formation(#role{}) -> {pos_integer(), tuple(), pos_integer()}.
get_formation(Role = #role{m_planes = #m_planes{formation = {FormationType, PosInfo, HId}, partners_hp_radio = PartnerHpRadio},
    partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    case PosInfo of
        [] ->
            #formation_sys{type = SysFormationType, pos_info = SysPosInfo, hallows_id = SysHallowsId} =
                formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_CHAPTER),
            NewSysPosInfo = [{Pos, Id, 0} || #formation_pos{pos = Pos, id = Id} <- SysPosInfo],
            NewSysPosInfo1 = filter_sys_formation_pos_info(NewSysPosInfo, PartnerHpRadio, PartnerList, []),
            {SysFormationType, NewSysPosInfo1, SysHallowsId};
        _ ->
            NewPosInfo = filter_formation_pos_info(PosInfo, PartnerHpRadio, []),
            {FormationType, NewPosInfo, HId}
    end.

%% @doc 使用物品恢复
-spec reply(#role{}) -> {ok, #role{}}.
reply(#role{m_planes = #m_planes{floor = 0}}) ->
    {false, ?T("请先进入位面地图")};
reply(#role{m_planes = #m_planes{partners_hp_radio = []}}) ->
    {false, ?T("当前英雄都是满血，无需使用")};
reply(Role = #role{m_planes = Planes}) ->
    NextUpdateUnixtime = get_next_update_unixtime(),
    Now = date:unixtime(),
    case Now =< (NextUpdateUnixtime - 600) of
        true ->
            BuffPlanes = planes_evt_lib:buff_special_ext(item, Planes),
            NewPlanes = BuffPlanes#m_planes{partners_hp_radio = [], is_spar = ?true},
            NewRole = Role#role{m_planes = NewPlanes},
            notice:alert(?T("在永恒晶石的帮助下，英雄恢复了生命力")),
            push(NewRole, 28613),
            {ok, NewRole};
        _ ->
            {false, ?T("本轮位面征战已关闭，不能使用永恒晶石，请等待下次重置")}
    end.


%% @doc 判断是否能跳过战斗
-spec can_skip_combat(#role{}) -> true | {false, binary()}.
can_skip_combat(#role{lev = Lev}) ->
    LimitLev = ?planes_skip_battle_lev,
    case Lev >= LimitLev of
        true -> true;
        _ -> {false, ?T("等级不够，不能跳过战斗")}
    end.

%% @doc 是否活动期间
-spec is_open_holiday(#role{}) -> integer().
is_open_holiday(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7009_rank_secret_dun, ?hd_97009_rank_secret_dun, ?hd_997009_rank_secret_dun]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true ->
                    ?true;
                _ ->
                    ?false
            end;
        _ ->
            ?false
    end.

%% @doc 计算怪物事件攻血放大后的战力
get_monster_real_power(DataExt, Partners) ->
    NewStrengthRadio =
        case lists:keyfind(strength, 1, DataExt) of
            {strength, _, {hp_max_per, HpRadio}, {atk_per, AtkRadio}} ->
                {HpRadio, AtkRadio};
            _ ->
                {1000, 1000}
        end,
    Fun = fun(P = #partner{all_attr = AllAttr}) ->
        NAttr = base_ratio(NewStrengthRadio, AllAttr),
        P1 = P#partner{all_attr = NAttr},
        #partner{power = Power} = partner_lib:calc_power(P1),
        Power
          end,
    ExpendPower = lists:sum([Fun(SingP) || SingP <- Partners]),
    ExpendPower.

%% @doc 生成地图时生成怪物事件
-spec get_monster_tile(#planes_tile{}, #role{}) -> #planes_tile{} | {false, string()}.
get_monster_tile(PlanesTile = #planes_tile{evt_id = EvtId}, Role = #role{lev = RoleLev, m_planes = #m_planes{dun_power = MaxPower}}) ->
    case planes_data:get_evt(EvtId) of
        #planes_evt_data{type = ?planes_event_monster, ext = DataExt} ->
            CalculatingCoefficient = ?planes_calculating_coefficient,
            MinimumEffect = ?planes_minimum_effectiveness,
            MathArgs = round(RoleLev / 5 * CalculatingCoefficient),
            RealPower = MinimumEffect + round((MaxPower - MinimumEffect) / MathArgs) * MathArgs,
            RealPower1 = trunc(RealPower),
            Return =
                case lists:keyfind(group, 1, DataExt) of
                    {group, GroupId} ->
                        case lists:keyfind(radio, 1, DataExt) of
                            {radio, Radio} ->
                                RealPower2 = round(RealPower1 * Radio / 1000),
                                case planes_data:get_robot_ids({GroupId, RealPower2}) of
                                    IdList when is_list(IdList) ->
                                        {?true, IdList, RealPower2};
                                    _ ->
                                        false
                                end;
                            _ ->
                                false
                        end;
                    _ ->
                        false
                end,


            case Return of
                {?true, IdList1, NewPower} ->
                    case util:rand_list(IdList1, 2) of
                        {FightId, _} ->
                            Name1 =
                                case planes_data:get_event_name(EvtId) of
                                    undefined ->
                                        ?T("首领怪物");
                                    Name0 ->
                                        Name0
                                end,
                            Name = <<Name1/binary>>,
                            #{partners := Partners, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill}, sprite_info := {SpriteLev, SpriteBreakLev, Sprites}} = robot:get(Role#role{max_power = NewPower}, FightId, #{max_num => 5}),
                            ExpendPower  = get_monster_real_power(DataExt, Partners),
                            PosInfo = [{Pid1, Pid1} || #partner{id = Pid1} <- Partners],
                            NewPlanesTile = PlanesTile#planes_tile{combat_power = ExpendPower, ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}]},
                            NewPlanesTile;
                        _ ->
                            {false, ?T("没有对应的怪物")}
                    end;
                _ ->
                    {false, ?T("没有对应的怪物")}
            end;
        _ ->
            {false, ?T("没有对应的怪物")}
    end.

%% @doc 得到守护对手
-spec get_guard_tile(#role{}, #planes_tile{}, #planes_evt_data{}, pos_integer(), pos_integer()) -> #planes_tile{} | {false, string()}.
get_guard_tile(Role = #role{lev = RoleLev, m_planes = #m_planes{dun_power = MaxPower}}, PlanesTile, #planes_evt_data{ext = DataExt}, Floor, Difficulty) ->
    CalculatingCoefficient = ?planes_calculating_coefficient,
    MinimumEffect = ?planes_minimum_effectiveness,
    MathArgs = round(RoleLev / 5 * CalculatingCoefficient),
    RealPower = MinimumEffect + round((MaxPower - MinimumEffect) / MathArgs) * MathArgs,
    case lists:keyfind(group, 1, DataExt) of
        {group, GroupId} ->
            case planes_data:get_guard_ext({GroupId, MaxPower}) of
                NewDataExt when is_list(NewDataExt) ->
                    case lists:keyfind(power, 1, NewDataExt) of
                        {power, PowerList} ->
                            case PowerList of
                                [{MinRadio, _MaxRadio} | _Rest] ->
                                    put(planes_guard_robot, MinRadio);
                                _ ->
                                    put(planes_guard_robot, 1000)
                            end,
                            RealPower1 = trunc(RealPower),
                            get_get_arena_defend1(PowerList, RealPower1, Role, PlanesTile, Floor, Difficulty, DataExt);
                        _ ->
                            {false, ?T("战斗参数错误")}
                    end;
                _ ->
                    {false, ?T("战斗参数错误")}
            end;
        _ ->
            {false, ?T("战斗参数错误")}
    end.

%% @doc 统计这行有多少守卫事件
-spec put_planes_guard_init_power_list(list(), pos_integer(), tuple()) -> skip.
put_planes_guard_init_power_list(DataExt, MaxPower, Label) ->
    case lists:keyfind(group, 1, DataExt) of
        {group, GroupId} ->
            case planes_data:get_guard_ext({GroupId, MaxPower}) of
                NewDataExt when is_list(NewDataExt) ->
                    case lists:keyfind(power, 1, NewDataExt) of
                        {power, PowerList} ->
                            case get(planes_guard_init_power_list) of
                                OldPowerList when is_list(OldPowerList) ->
                                    put(planes_guard_init_power_list, [{Label, PowerList} | OldPowerList]);
                                _ ->
                                    put(planes_guard_init_power_list, [{Label, PowerList}])
                            end;
                        _ ->
                            skip
                    end;
                _ ->
                    skip
            end;
        _ ->
            skip
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%检查进入副本条件
check_enter_dun_cond([], _Role) -> ok;
check_enter_dun_cond([lev | Rest], Role = #role{lev = Lev}) ->
    LimitLev = ?planes_open_lev,
    case Lev >= LimitLev of
        true ->
            check_enter_dun_cond(Rest, Role);
        _ ->
            {false, ?T("等级不够")}
    end;
check_enter_dun_cond(_, _Role) ->
    {false, ?T("参数错误")}.

%%生成层数数据
create_floor(Role = #role{m_planes = Planes = #m_planes{floor_list = FloorList, is_pass = IsPass, dun_power = DunPower}}, Floor, Difficulty) ->
    case planes_data:get_map_id({Floor, Difficulty}) of
        {FirstMapId, MapId} ->
            %%选择用的地图id
            FirstMapMaxPower = ?planes_first_map_max_power,
            UseMapId =
                case IsPass of
                    ?false when DunPower < FirstMapMaxPower ->
                        FirstMapId;
                    _ ->
                        MapId
                end,
            %%获得行数和事件
            AllEventIds = [{DataLine, [DataTile1, DataTile2, DataTile3, DataTile4, DataTile5]}
                || {DataMapId, DataLine, DataTile1, DataTile2, DataTile3, DataTile4, DataTile5}
                    <- planes_data:get_event_id(), DataMapId =:= UseMapId],
            %%生成这一层的格子事件
            case create_floor1(Floor, MapId, AllEventIds, Difficulty, Role) of
                FloorEvents when is_record(FloorEvents, planes_floor) ->
                    NewFloorList = lists:keystore(Floor, #planes_floor.floor, FloorList, FloorEvents),
                    NewPlanes = Planes#m_planes{floor = Floor, floor_list = NewFloorList},
                    NewRole = Role#role{m_planes = NewPlanes},
                    NewRole;
                {false, Reason} ->
                    {false, Reason}
            end;
        _ ->
            {false, ?T("没有对应的地图")}
    end.

%%生成层数数据
create_floor1(Floor, MapId, AllEventIds, Difficulty, Role) ->
    put(fight_ids, []),
    case create_floor2(AllEventIds, [], Role, Floor, Difficulty) of
        %%生成格子列表
        TileList when is_list(TileList) ->
            %%用第一行作为出生点
            case [P || P = #planes_tile{label = {1, _}} <- TileList] of
                [] ->
                    {false, ?T("没有出生点")};
                [FirstPlanesTile = #planes_tile{label = {FirstLine, FirstIndex}} | _] ->
                    NewFirstPlanesTile = FirstPlanesTile#planes_tile{is_walk = ?true},
                    NewTileList = lists:keyreplace({FirstLine, FirstIndex}, #planes_tile.label, TileList, NewFirstPlanesTile),
                    FightIds1 =
                    case get(fight_ids) of
                        FightIds when is_list(FightIds) ->
                            FightIds;
                        _ ->
                            []
                    end,
                    #planes_floor{floor = Floor, line = FirstLine, index = FirstIndex, map_id = MapId, tile_list = NewTileList, difficulty = Difficulty, fight_ids = FightIds1};
                _ ->
                    {false, ?T("没有出生点")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%%生成格子事件
create_floor2([], TileList, _Role, _Floor, _Difficulty) ->
    TileList;
create_floor2([{Line, TileIds} | Rest], TileList, Role, Floor, Difficulty) ->
    %%生成这一行的事件数据
    put(planes_guard_init_power_list, []),
    LineTileList = create_floor3(Line, TileIds, 1, [], [], Role, Floor, Difficulty),
    case get(planes_guard_init_power_list) of
        [] when Line =:= 2 ->
            planes_evt:init_guard(Role, Floor, [], [], 3);
        [] ->
            skip;
        LabelPowerList ->
            %%初始化第2行的守卫事件
            planes_evt:init_guard(Role, Floor, LabelPowerList, [], 3)
    end,
    create_floor2(Rest, LineTileList ++ TileList, Role, Floor, Difficulty);
create_floor2(_, TileList, _Role, _Floor, _Difficulty) ->
    TileList.

%%生成格子事件
create_floor3(_Line, [], _Index, _OldEventIds, OldLineTileList, _Role, _Floor, _Difficulty) ->
    OldLineTileList;
%%组id大于0说明这个格子有事件
create_floor3(Line, [GroupId | Rest], Index, OldEventIds, OldLineTileList, Role, Floor, Difficulty) when GroupId > 0 ->
    Tile = #planes_tile{evt_id = EvtId} =
    case planes_data:get_events(GroupId) of
        EvtList when is_list(EvtList) ->
            create_title(Line, Index, OldEventIds, EvtList, Role, Floor, Difficulty);
        _ ->
            #planes_tile{label = {Line, Index}, evt_id = 0}
    end,
    create_floor3(Line, Rest, Index + 1, [EvtId | OldEventIds], [Tile | OldLineTileList], Role, Floor, Difficulty);
%%这个格子没事件
create_floor3(Line, [_GroupId | Rest], Index, OldEventIds, OldLineTileList, Role, Floor, Difficulty) ->
    create_floor3(Line, Rest, Index + 1, OldEventIds, OldLineTileList, Role, Floor, Difficulty);
create_floor3(_Line, _, _Index, _OldEventIds, OldLineTileList, _Role, _Floor, _Difficulty) ->
    OldLineTileList.

%%生成格子事件
create_title(Line, Index, OldEventIds, EvtList, Role = #role{m_planes = #m_planes{dun_power = MaxPower}}, Floor, Difficulty) ->
    case util:rand_list(EvtList, 2) of
        NowEvtData = {EvtId, _, LimitNum} ->
            ShowCombatLine = ?planes_show_combat_line + 1,
            case planes_data:get_evt(EvtId) of
                %%怪物事件要先匹配到怪物
                #planes_evt_data{type = ?planes_event_monster} when Line =< ShowCombatLine ->
                    NowNum = length([1 || EventId <- OldEventIds, EventId =:= EvtId]),
                    case NowNum < LimitNum of
                        true ->
                            PlanesTile = #planes_tile{label = {Line, Index}, evt_id = EvtId},
                            case get_monster_tile(PlanesTile, Role) of
                                NewPlanesTile = #planes_tile{} ->
                                    NewPlanesTile;
                                _ ->
                                    #planes_tile{label = {Line, Index}, evt_id = EvtId}
                            end;
                        _ ->
                            create_title(Line, Index, OldEventIds, EvtList -- [NowEvtData], Role, Floor, Difficulty)
                    end;
                %%守卫事件要先匹配到守卫 统计第2行有守卫的事件
                #planes_evt_data{type = ?planes_event_guard, ext = DataExt} when Line =:= 2 ->
                    NowNum = length([1 || EventId <- OldEventIds, EventId =:= EvtId]),
                    case NowNum < LimitNum of
                        true ->
                            Label = {Line, Index},
                            put_planes_guard_init_power_list(DataExt, MaxPower, Label),
                            #planes_tile{label = Label, evt_id = EvtId};
%%                            case get_guard_tile(Role, PlanesTile, EvtData, Floor, Difficulty)  of
%%                                NewPlanesTile = #planes_tile{} ->
%%                                    NewPlanesTile;
%%                                _ ->
%%                                    #planes_tile{label = {Line, Index}, evt_id = EvtId}
%%                            end;
                        _ ->
                            create_title(Line, Index, OldEventIds, EvtList -- [NowEvtData], Role, Floor, Difficulty)
                    end;
                #planes_evt_data{} ->
                    NowNum = length([1 || EventId <- OldEventIds, EventId =:= EvtId]),
                    case NowNum < LimitNum of
                        true ->
                            #planes_tile{label = {Line, Index}, evt_id = EvtId};
                        _ ->
                            create_title(Line, Index, OldEventIds, EvtList -- [NowEvtData], Role, Floor, Difficulty)
                    end;
                _ ->
                    #planes_tile{label = {Line, Index}, evt_id = 0}
            end;
        _ ->
            #planes_tile{label = {Line, Index}, evt_id = 0}
    end.

%%检查进入下一层
check_enter_floor([], _Floor, _Difficulty, _Role) -> ok;
check_enter_floor([lev | Rest], Floor, Difficulty, Role = #role{lev = Lev}) ->
    LimitLev = ?planes_open_lev,
    case Lev >= LimitLev of
        true ->
            check_enter_floor(Rest, Floor, Difficulty, Role);
        _ ->
            {false, ?T("等级不够")}
    end;
check_enter_floor([floor | Rest], Floor, Difficulty,
    Role = #role{m_planes = #m_planes{floor = RoleFloor, floor_list = FloorList}}) ->
    case RoleFloor + 1 =:= Floor of
        true ->
            case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
                #planes_floor{} ->
                    {false, ?T("已有下一层的数据")};
                _ ->
                    check_enter_floor(Rest, Floor, Difficulty, Role)
            end;
        _ ->
            {false, ?T("层数参数错误")}
    end;
check_enter_floor([reward | Rest], Floor, Difficulty,
    Role = #role{m_planes = #m_planes{floor = RoleFloor, floor_list = FloorList}}) ->
    case lists:keyfind(RoleFloor, #planes_floor.floor, FloorList) of
        #planes_floor{is_reward = ?false} ->
            {false, ?T("通关宝箱还未领取")};
        #planes_floor{} ->
            check_enter_floor(Rest, Floor, Difficulty, Role);
        _ ->
            {false, ?T("找不到该层数据")}
    end;
check_enter_floor([treasure | Rest], Floor, Difficulty,
    Role = #role{m_planes = #m_planes{floor = RoleFloor, floor_list = FloorList}}) ->
    case lists:keyfind(RoleFloor, #planes_floor.floor, FloorList) of
        #planes_floor{is_treasure = ?true} ->
            {false, ?T("还有宝箱未领取")};
        #planes_floor{} ->
            check_enter_floor(Rest, Floor, Difficulty, Role);
        _ ->
            {false, ?T("找不到该层数据")}
    end;
check_enter_floor([tower | Rest], Floor, Difficulty,
    Role = #role{m_star_tower = #m_star_tower{max_tower = MaxTower}, m_planes = #m_planes{dun_power = DunPower}}) ->
    LimitTowerLev = ?planes_difficult_limit_lev,
    LimitPower = ?planes_difficult_max_power,
    case Difficulty of
        ?planes_difficulty_difficult when MaxTower < LimitTowerLev orelse DunPower < LimitPower ->
            {false, ?T("不能选取该难度")};
        _ ->
            check_enter_floor(Rest, Floor, Difficulty, Role)
    end;
check_enter_floor(_, _Floor, _Difficulty, _Role) ->
    {false, ?T("参数错误")}.

%%检测是否可以刷新
check_update_time(LastTime) ->
    StartUnixTime = date:datetime_to_seconds(?planes_start_unixtime),
    Now = date:unixtime(),
    case StartUnixTime < Now of
        true ->
            LastUpdateTime = get_last_update_time(),
            case LastTime < LastUpdateTime of
                true ->
                    ok;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%%得到上一次重置的时间戳
get_last_update_time() ->
    StartUnixTime = date:datetime_to_seconds(?planes_start_unixtime),
    Now = date:unixtime(),
    UpdateDay = ?planes_update_day,
    DiffDay = date:day_diff(StartUnixTime, Now),
    LastUpdateDay = DiffDay rem UpdateDay,
    case LastUpdateDay > 0 of
        true ->
            date:unixtime({zero, Now - LastUpdateDay * ?day_s});
        _ ->
            TodayZero = date:unixtime({zero, Now}),
            case Now >= TodayZero of
                true ->
                    TodayZero;
                _ ->
                    date:unixtime({zero, Now - UpdateDay * ?day_s})
            end
    end.

%%检测该层通关奖励的条件
check_floor_reward(Floor, FloorList, Lev) ->
    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
        PlanesFloor = #planes_floor{is_reward = ?false, is_can_reward = ?true, difficulty = Difficulty} ->
            case planes_data:get_floor_reward({Floor, Difficulty, Lev}) of
                RewardList when is_list(RewardList) ->
                    {ok, RewardList, PlanesFloor};
                _ ->
                    {false, ?T("没有该范围内的奖励")}
            end;
        _ ->
            {false, ?T("不能领取通关奖励")}
    end.

%%检测阵法是否合法
check_formation_pos_info_([], _Role, L, _L2) ->
    {ok, L};
check_formation_pos_info_([{_Pos, 0, _} | T], Role, L, L2) ->
    check_formation_pos_info_(T, Role, L, L2);
check_formation_pos_info_([{Pos, PId, 0} | T], Role, L, L2) when Pos >= 1 andalso Pos =< 5 ->
    FilterL = [1 || {_, PId1, Isflag} <- L, PId1 =:= PId, Isflag =:= 0],
    case FilterL =:= [] of
        true ->
            case partner_lib:get_partner(Role, PId) of
                #partner{end_time = EndTime} when EndTime =/= 0 ->
                    {false, ?T("赋能英雄不能参与该玩法")};
                #partner{bid = Bid} ->
                    case lists:member(Bid, L2) of
                        false ->
                            case lists:keymember(Pos, 1, L) of
                                true ->
                                    {false, ?T("一个位置只能上一个英雄")};
                                _ ->
                                    check_formation_pos_info_(T, Role, [{Pos, PId, 0} | L], [Bid | L2])
                            end;
                        _ ->
                            {false, ?T("不能同时上阵2个相同英雄")}
                    end;
                _ ->
                    {false, ?T("没有该伙伴")}
            end;
        _ ->
            {false, ?T("伙伴重复上阵")}
    end;
check_formation_pos_info_([{Pos, PId, _} | T], Role = #role{m_planes = #m_planes{load_partners = LoadPartners}}, L, L2) when Pos >= 1 andalso Pos =< 5 ->
    FilterL = [1 || {_, PId1, Isflag} <- L, PId1 =:= PId, Isflag =:= 1],
    case FilterL =:= [] of
        true ->
            case lists:keyfind(PId, #planes_load_partner.pos, LoadPartners) of
                #planes_load_partner{bid = Bid} ->
                    case lists:member(Bid, L2) of
                        false ->
                            case lists:keymember(Pos, 1, L) of
                                true ->
                                    {false, ?T("一个位置只能上一个英雄")};
                                _ ->
                                    check_formation_pos_info_(T, Role, [{Pos, PId, 1} | L], [Bid | L2])
                            end;
                        _ ->
                            {false, ?T("不能同时上阵2个相同英雄")}
                    end;
                _ ->
                    {false, ?T("没有该伙伴")}
            end;
        _ ->
            {false, ?T("伙伴重复上阵")}
    end;
check_formation_pos_info_(_, _Role, _L, _L2) ->
    {false, ?T("参数非法")}.

%%转换28609客户端信息
push_28609([], PushList) ->
    PushList;
push_28609([{PartnerId, Radio} | Rest], PushList) when is_integer(PartnerId) ->
    push_28609(Rest, [{0, PartnerId, Radio} | PushList]);
push_28609([{{PartnerId, _}, Radio} | Rest], PushList) ->
    push_28609(Rest, [{1, PartnerId, Radio} | PushList]);
push_28609(_, PushList) ->
    PushList.

%%得到阵型对应的英雄数据
get_formation_partner([], _, _, PushPartners) ->
    PushPartners;
get_formation_partner([{_, Id, ?false} | Rest], PartnerList, LoadPartners, PushPartners) ->
    case lists:keyfind(Id, #partner.id, PartnerList) of
        Partner = #partner{} ->
            get_formation_partner(Rest, PartnerList, LoadPartners, [Partner | PushPartners]);
        _ ->
            get_formation_partner(Rest, PartnerList, LoadPartners, PushPartners)
    end;
get_formation_partner([{_, Id, _} | Rest], PartnerList, LoadPartners, PushPartners) ->
    case lists:keyfind(Id, #planes_load_partner.pos, LoadPartners) of
        Partner = #planes_load_partner{} ->
            get_formation_partner(Rest, PartnerList, LoadPartners, [Partner | PushPartners]);
        _ ->
            get_formation_partner(Rest, PartnerList, LoadPartners, PushPartners)
    end;
get_formation_partner(_, _, _, PushPartners) ->
    PushPartners.

%%得到推送的英雄
get_28610_partners(_, _, [], PushPartners) ->
    PushPartners;
get_28610_partners(PartnerList, LoadPartners, [{Type, Id} | Rest], PushPartners) ->
    case Type =:= 1 of
        true ->
            case lists:keyfind(Id, #planes_load_partner.pos, LoadPartners) of
                Partner = #planes_load_partner{} ->
                    get_28610_partners(PartnerList, LoadPartners, Rest, [Partner | PushPartners]);
                _ ->
                    get_28610_partners(PartnerList, LoadPartners, Rest, PushPartners)
            end;
        _ ->
            case lists:keyfind(Id, #partner.id, PartnerList) of
                Partner = #partner{} ->
                    get_28610_partners(PartnerList, LoadPartners, Rest, [Partner | PushPartners]);
                _ ->
                    get_28610_partners(PartnerList, LoadPartners, Rest, PushPartners)
            end
    end;
get_28610_partners(_, _, _, PushPartners) ->
    PushPartners.

%%过滤不符合条件的剧情阵容英雄
filter_sys_formation_pos_info([], _, _, NewSysPosInfo) ->
    NewSysPosInfo;
filter_sys_formation_pos_info([{Pos, Id, IsFlag} | Rest], PartnerHpRadio, PartnerList, NewSysPosInfo) ->
    {LimitLev, LimitStar, LimitBreak} = ?planes_filter_condition,
    case lists:keyfind(Id, #partner.id, PartnerList) of
        #partner{lev = Lev, star = Star, break_lev = BreakLev} when Lev >= LimitLev, Star >= LimitStar, BreakLev >= LimitBreak ->
            case lists:keyfind(Id, 1, PartnerHpRadio) of
                {_, 0} ->
                    filter_sys_formation_pos_info(Rest, PartnerHpRadio, PartnerList, NewSysPosInfo);
                _ ->
                    filter_sys_formation_pos_info(Rest, PartnerHpRadio, PartnerList, [{Pos, Id, IsFlag} | NewSysPosInfo])
            end;
        _ ->
            filter_sys_formation_pos_info(Rest, PartnerHpRadio, PartnerList, NewSysPosInfo)
    end;
filter_sys_formation_pos_info(_, _, _, NewSysPosInfo) ->
    NewSysPosInfo.

%%过滤死亡的英雄
filter_formation_pos_info([], _, NewPosInfo) ->
    NewPosInfo;
filter_formation_pos_info([{Pos, Id, 0} | Rest], PartnerHpRadio, NewPosInfo) ->
    case lists:keyfind(Id, 1, PartnerHpRadio) of
        {_, 0} ->
            filter_formation_pos_info(Rest, PartnerHpRadio, NewPosInfo);
        _ ->
            filter_formation_pos_info(Rest, PartnerHpRadio, [{Pos, Id, 0} | NewPosInfo])
    end;
filter_formation_pos_info([{Pos, Id, Type} | Rest], PartnerHpRadio, NewPosInfo) ->
    case lists:keyfind({Id, <<>>}, 1, PartnerHpRadio) of
        {_, 0} ->
            filter_formation_pos_info(Rest, PartnerHpRadio, NewPosInfo);
        _ ->
            filter_formation_pos_info(Rest, PartnerHpRadio, [{Pos, Id, Type} | NewPosInfo])
    end;
filter_formation_pos_info(_, _, NewPosInfo) ->
    NewPosInfo.

%%转换客户端数据
push_28613_own([], _, _, _, _, OldPushList) ->
    OldPushList;
push_28613_own([#partner{id = PartnerId, bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, power = Power, use_skin = UseSkin} | Rest], PartnerHpRadio, LimitLev, LimitStar, LimitBreak, OldPushList) ->
    case Lev >= LimitLev andalso Star >= LimitStar andalso BreakLev >= LimitBreak of
        true ->
            case lists:keyfind(PartnerId, 1, PartnerHpRadio) of
                {_, Radio} ->
                    Push = {0, PartnerId, Bid, Lev, Star, Power, Radio, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]},
                    push_28613_own(Rest, PartnerHpRadio, LimitLev, LimitStar, LimitBreak, [Push | OldPushList]);
                _ ->
                    Push = {0, PartnerId, Bid, Lev, Star, Power, 100, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]},
                    push_28613_own(Rest, PartnerHpRadio, LimitLev, LimitStar, LimitBreak, [Push | OldPushList])
            end;
        _ ->
            push_28613_own(Rest, PartnerHpRadio, LimitLev, LimitStar, LimitBreak, OldPushList)
    end;
push_28613_own(_, _, _, _, _, OldPushList) ->
    OldPushList.

%%转换客户端数据
push_28613_load([], _, OldPushList) ->
    OldPushList;
push_28613_load([#planes_load_partner{pos = PartnerId, bid = Bid, lev = Lev, star = Star, use_skin = UseSkin, power = Power} | Rest], PartnerHpRadio, OldPushList) ->
    case lists:keyfind({PartnerId, <<>>}, 1, PartnerHpRadio) of
        {_, Radio} ->
            Push = {1, PartnerId, Bid, Lev, Star, Power, Radio, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]},
            push_28613_load(Rest, PartnerHpRadio, [Push | OldPushList]);
        _ ->
            Push = {1, PartnerId, Bid, Lev, Star, Power, 100, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]},
            push_28613_load(Rest, PartnerHpRadio, [Push | OldPushList])
    end;
push_28613_load(_, _, OldPushList) ->
    OldPushList.

%%  检测是否有第一次对话
session(Role = #role{m_planes = Planes = #m_planes{session_ids = SessionIds}}, Condition) ->
    case planes_data:get_session([Condition]) of
        Id when is_integer(Id) ->
            case lists:member(Id, SessionIds) of
                true ->
                    Role;
                _ ->
                    NewSessionIds = [Id | SessionIds],
                    NewPlanes = Planes#m_planes{session_ids = NewSessionIds},
                    NewRole = Role#role{m_planes = NewPlanes},
                    push(NewRole, 28615, {Id}),
                    NewRole
            end;
        _ ->
            Role
    end.

%%计算Buff加成战力和统计Buff
%%calc_buff_power([], PushPartners, _BuffsExt, _Floor, PushBuffs) ->
%%    {PushPartners, PushBuffs};
%%calc_buff_power([BuffId | Rest], PushPartners, BuffsExt, Floor, PushBuffs) ->
%%    case planes_data:get_buff_client(BuffId) of
%%        {Quality, Radio, FloorLimitList} ->
%%            case lists:member(Floor, FloorLimitList) of
%%                true ->
%%                    NewPushBuffs =
%%                        case lists:keyfind(Quality, 1, PushBuffs) of
%%                            {Quality, OldNum} ->
%%                                lists:keyreplace(Quality, 1, PushBuffs,  {Quality, OldNum + 1});
%%                            _ ->
%%                                [{Quality, 1} | PushBuffs]
%%
%%                        end,
%%                    case planes_data:get_buff(BuffId) of
%%                        {Range, Effect, _} ->
%%                            NewRadio =
%%                            case lists:keyfind(revive_item, 1, Effect) of
%%                                {revive_item, _, _} ->
%%                                    case lists:keyfind(BuffId, 1, BuffsExt) of
%%                                        {BuffId, Time} ->
%%                                            Radio * Time;
%%                                        _ ->
%%                                            Radio
%%                                    end;
%%                                _ ->
%%                                    case lists:keyfind(battle_win, 1, Effect) of
%%                                        {battle_win, _, _} ->
%%                                            case lists:keyfind(BuffId, 1, BuffsExt) of
%%                                                {BuffId, Time} ->
%%                                                    Radio * Time;
%%                                                _ ->
%%                                                    Radio
%%                                            end;
%%                                        _ ->
%%                                            Radio
%%                                    end
%%                            end,
%%                            NewPartners = calc_partner_power(PushPartners, Range, NewRadio, []),
%%                            calc_buff_power(Rest, NewPartners, BuffsExt, Floor, NewPushBuffs);
%%                        _ ->
%%                            calc_buff_power(Rest, PushPartners, BuffsExt, Floor, NewPushBuffs)
%%                    end;
%%                _ ->
%%                    calc_buff_power(Rest, PushPartners, BuffsExt, Floor, PushBuffs)
%%            end;
%%        _ ->
%%            calc_buff_power(Rest, PushPartners, BuffsExt, Floor, PushBuffs)
%%    end;
%%calc_buff_power(_, PushPartners, _BuffsExt, _Floor, PushBuffs) ->
%%    {PushPartners, PushBuffs}.

%%得到推送的buff种类
get_push_buffs([], _Floor, PushBuffs) ->
    PushBuffs;
get_push_buffs([BuffId | Rest], Floor, PushBuffs) ->
    case planes_data:get_buff_client(BuffId) of
        {Quality, _Radio, FloorLimitList} ->
            case lists:member(Floor, FloorLimitList) of
                true ->
                    NewPushBuffs =
                        case lists:keyfind(Quality, 1, PushBuffs) of
                            {Quality, OldNum} ->
                                lists:keyreplace(Quality, 1, PushBuffs,  {Quality, OldNum + 1});
                            _ ->
                                [{Quality, 1} | PushBuffs]

                        end,
                    get_push_buffs(Rest, Floor, NewPushBuffs);
                _ ->
                    get_push_buffs(Rest, Floor, PushBuffs)
            end;
        _ ->
            get_push_buffs(Rest, Floor, PushBuffs)
    end;
get_push_buffs(_BuffList, _Floor, PushBuffs) ->
    PushBuffs.

%%计算Buff加成战力和统计Buff
calc_buff_power(_AllBuffs, [], _BuffsExt, _Floor, NewPowerPartners) ->
    NewPowerPartners;
calc_buff_power(AllBuffs, [Partner = #partner{power = Power} | Rest],
    BuffsExt, Floor, NewPowerPartners) ->
    Radio = get_all_radio(AllBuffs, BuffsExt, Floor, Partner, 0),
    NewPower = round((1 + Radio / 1000) * Power),
    NewPartner = Partner#partner{power = NewPower},
    calc_buff_power(AllBuffs, Rest, BuffsExt, Floor, [NewPartner | NewPowerPartners]);
calc_buff_power(AllBuffs, [Partner = #planes_load_partner{power = Power} | Rest],
    BuffsExt, Floor, NewPowerPartners) ->
    Radio = get_all_radio(AllBuffs, BuffsExt, Floor, Partner, 0),
    NewPower = round((1 + Radio / 1000) * Power),
    NewPartner = Partner#planes_load_partner{power = NewPower},
    calc_buff_power(AllBuffs, Rest, BuffsExt, Floor, [NewPartner | NewPowerPartners]);
calc_buff_power(_AllBuffs, PushPartners, _BuffsExt, _Floor, NewPowerPartners) ->
    PushPartners ++ NewPowerPartners.

%%计算Buff加成战力和统计Buff
get_all_radio([], _BuffsExt, _Floor, _Partner, Radio) ->
    Radio;
get_all_radio([BuffId | Rest], BuffsExt, Floor, Partner = #partner{camp_type = CampType, bid = BaseId, type = CareerType}, OldRadio) ->
    case planes_data:get_buff_client(BuffId) of
        {_Quality, Radio, FloorLimitList} ->
            case lists:member(Floor, FloorLimitList) of
                true ->
                    case planes_data:get_buff(BuffId) of
                        {Range, Effect, _} ->
                            Return =
                                case Range of
                                    [] ->
                                        ?true;
                                    [{career_type, CareerType}] ->
                                        ?true;
                                    [{camp_type, CampType}] ->
                                        ?true;
                                    [{partner, BaseId}] ->
                                        ?true;
                                    _ ->
                                        ?false
                                end,
                            case Return =:= ?true of
                                true ->
                                    NewRadio =
                                        case lists:keyfind(revive_item, 1, Effect) of
                                            {revive_item, _, _} ->
                                                case lists:keyfind(BuffId, 1, BuffsExt) of
                                                    {BuffId, Time} ->
                                                        Radio * Time;
                                                    _ ->
                                                        Radio
                                                end;
                                            _ ->
                                                case lists:keyfind(battle_win, 1, Effect) of
                                                    {battle_win, _, _} ->
                                                        case lists:keyfind(BuffId, 1, BuffsExt) of
                                                            {BuffId, Time} ->
                                                                Radio * Time;
                                                            _ ->
                                                                Radio
                                                        end;
                                                    _ ->
                                                        Radio
                                                end
                                        end,
                                    get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio + NewRadio);
                                _ ->
                                    get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio)
                            end;
                        _ ->
                            get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio)
                    end;
                _ ->
                    get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio)
            end;
        _ ->
            get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio)
    end;
get_all_radio([BuffId | Rest], BuffsExt, Floor, Partner = #planes_load_partner{bid = BaseId}, OldRadio) ->
    #partner_base_data{camp_type = CampType, type = CareerType} = partner_data:get_base(BaseId),
    case planes_data:get_buff_client(BuffId) of
        {_Quality, Radio, FloorLimitList} ->
            case lists:member(Floor, FloorLimitList) of
                true ->
                    case planes_data:get_buff(BuffId) of
                        {Range, Effect, _} ->
                            Return =
                                case Range of
                                    [] ->
                                        ?true;
                                    [{career_type, CareerType}] ->
                                        ?true;
                                    [{camp_type, CampType}] ->
                                        ?true;
                                    [{partner, BaseId}] ->
                                        ?true;
                                    _ ->
                                        ?false
                                end,
                            case Return =:= ?true of
                                true ->
                                    NewRadio =
                                        case lists:keyfind(revive_item, 1, Effect) of
                                            {revive_item, _, _} ->
                                                case lists:keyfind(BuffId, 1, BuffsExt) of
                                                    {BuffId, Time} ->
                                                        Radio * Time;
                                                    _ ->
                                                        Radio
                                                end;
                                            _ ->
                                                case lists:keyfind(battle_win, 1, Effect) of
                                                    {battle_win, _, _} ->
                                                        case lists:keyfind(BuffId, 1, BuffsExt) of
                                                            {BuffId, Time} ->
                                                                Radio * Time;
                                                            _ ->
                                                                Radio
                                                        end;
                                                    _ ->
                                                        Radio
                                                end
                                        end,
                                    get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio + NewRadio);
                                _ ->
                                    get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio)
                            end;
                        _ ->
                            get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio)
                    end;
                _ ->
                    get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio)
            end;
        _ ->
            get_all_radio(Rest, BuffsExt, Floor, Partner, OldRadio)
    end;
get_all_radio(_Rest, _BuffsExt, _Floor, _Partner, Radio) ->
    Radio.

%%计算Buff加成后英雄的战力
%%calc_partner_power([], _Range, _Radio, NewPartnerList) ->
%%    NewPartnerList;
%%calc_partner_power([Partner = #partner{camp_type = CampType, bid = BaseId, type = CareerType, power = Power} | Rest],
%%    Range, Radio, NewPartnerList) ->
%%    Return =
%%        case Range of
%%            [] ->
%%                ?true;
%%            [{career_type, CareerType}] ->
%%                ?true;
%%            [{camp_type, CampType}] ->
%%                ?true;
%%            [{partner, BaseId}] ->
%%                ?true;
%%            _ ->
%%                ?false
%%        end,
%%    case Return =:= ?true of
%%        true ->
%%            NewPower = round((1 + Radio / 1000) * Power),
%%            NewPartner = Partner#partner{power = NewPower},
%%            calc_partner_power(Rest, Range, Radio, [NewPartner | NewPartnerList]);
%%        _ ->
%%            calc_partner_power(Rest, Range, Radio, [Partner | NewPartnerList])
%%    end;
%%calc_partner_power([Partner = #planes_load_partner{bid = BaseId, power = Power} | Rest], Range, Radio, NewPartnerList) ->
%%    #partner_base_data{camp_type = CampType, type = CareerType} = partner_data:get_base(BaseId),
%%    Return =
%%        case Range of
%%            [] ->
%%                ?true;
%%            [{career_type, CareerType}] ->
%%                ?true;
%%            [{camp_type, CampType}] ->
%%                ?true;
%%            [{partner, BaseId}] ->
%%                ?true;
%%            _ ->
%%                ?false
%%        end,
%%    case Return =:= ?true of
%%        true ->
%%            NewPower = round((1 + Radio / 1000) * Power),
%%            NewPartner = Partner#planes_load_partner{power = NewPower},
%%            calc_partner_power(Rest, Range, Radio, [NewPartner | NewPartnerList]);
%%        _ ->
%%            calc_partner_power(Rest, Range, Radio, [Partner | NewPartnerList])
%%    end;
%%calc_partner_power(_, _Range, _Radio, NewPartnerList) ->
%%    NewPartnerList.

%%28622转换成客户端数据
client_28622([], Data) ->
    Data;
client_28622([LoadPartner = #planes_load_partner{artifacts = Artifacts, holy_eqm = HolyEqm, skills = Skills} | Rest], Data) ->
    NewArtifacts = [{ArtifactPos, item_lib:to_cli_items3(Items)} || {ArtifactPos, Items} <- Artifacts],
    NewHolyEqm = [item_lib:to_cli_items3(HolyItems) || HolyItems <- HolyEqm],
    NewSkills = [{Pos, SkillId} || {Pos, SkillId} <- Skills],
    NewLoadPartner = LoadPartner#planes_load_partner{artifacts = NewArtifacts, holy_eqm = NewHolyEqm, skills = NewSkills},
    client_28622(Rest, [NewLoadPartner | Data]);
client_28622(_, Data) ->
    Data.


%%执行得得到守护对手
get_get_arena_defend1([], RealPower, Role, PlanesTile, Floor, Difficulty, DataExt) ->
    MinRadio1 =
        case get(planes_guard_robot) of
            MinRadio when is_integer(MinRadio) ->
                MinRadio;
            _ ->
                1000
        end,
    RealPower1 = round(RealPower * MinRadio1 / 1000),
    case planes_data:get_monster_ids({Floor, Difficulty, RealPower1}) of
        IdList when is_list(IdList) ->
            case util:rand_list(IdList, 2) of
                {FightId, _} ->
                    Name1 = util:rand_list(random_name_data:arena_list(1)),
                    Name2 = util:rand_list(random_name_data:arena_list(2)),
                    Name3 = util:rand_list(random_name_data:arena_list(3)),
                    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
                    #{partners := Partners, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill}, sprite_info := {SpriteLev, SpriteBreakLev, Sprites}}
                        = robot:get(Role#role{max_power = RealPower1}, FightId, #{max_num => 5}),
                    ExpendPower = get_monster_real_power(DataExt, Partners),
                    PosInfo = [{Pid1, Pid1} || #partner{id = Pid1} <- Partners],
                    NewPlanesTile = PlanesTile#planes_tile{combat_power = ExpendPower, ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}]},
                    NewPlanesTile;
                _ ->
                    {false, ?T("没有对应的怪物")}
            end;
        _ ->
            {false, ?T("没有对应的怪物")}
    end;
get_get_arena_defend1([{MinRadio, MaxRadio} | Rest], RealPower, Role = #role{id = RoleId, lev = RoleLev}, PlanesTile, Floor, Difficulty, DataExt) ->
    MatchMinPower = round(MinRadio * RealPower / 1000),
    MatchMaxPower = round(MaxRadio * RealPower / 1000),
    FightIds1 =
        case get(fight_ids) of
            FightIds when is_list(FightIds) ->
                FightIds;
            _ ->
                []
        end,
    case planes_evt_lib:do_match_by_power(MatchMinPower, MatchMaxPower, [RoleId | FightIds1], RoleLev) of
        {ok, ArenaId, Name} ->
            case role_robot:get_role(ArenaId) of
                {ok, Robot = #role_robot{partners = Partners, m_sprite_tree = #m_sprite_tree{lev = SpriteLev, break_lev = SpriteBreakLev, sprites = Sprites}}} ->
                    #formation_sys{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
                    {_PList, SaveList} = get_push_list(PosInfo, Partners, [], []),
                    NewPosInfo = [{Pos1, Pid1} || #formation_pos{pos = Pos1, id = Pid1} <- PosInfo],
                    put(fight_ids, [ArenaId | FightIds1]),
                    ExpendPower = get_monster_real_power(DataExt, SaveList),
                    NewPlanesTile = PlanesTile#planes_tile{combat_power = ExpendPower, ext = [{ArenaId, Name, FormationType, NewPosInfo, HallowsId, SaveList, SpriteLev, SpriteBreakLev, Sprites}]},
                    NewPlanesTile;
                _ ->
                    get_get_arena_defend1(Rest, RealPower, Role, PlanesTile, Floor, Difficulty, DataExt)
            end;
        _ ->
            get_get_arena_defend1(Rest, RealPower, Role, PlanesTile, Floor, Difficulty, DataExt)
    end;
get_get_arena_defend1(_Rest, _RealPower, _Role, _PlanesTile, _Floor, _Difficulty, _DataExt) ->
    {false, ?T("参数错误")}.

%%获得推送的英雄
get_push_list([], _Partners, PushList, SaveList) ->
    {PushList, SaveList};
get_push_list([#formation_pos{pos = Pos, id = PId} | Rest], Partners, PushList, SaveList) ->
    case lists:keyfind(PId, #partner.id, Partners) of
        Partner = #partner{bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} ->
            get_push_list(Rest, Partners, [{PId, Pos, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], 100} | PushList], [Partner | SaveList]);
        _ ->
            get_push_list(Rest, Partners, PushList, SaveList)
    end;
get_push_list(_, _Partners, PushList, SaveList) ->
    {PushList, SaveList}.

%%属性加成
base_ratio({HpRadio, AtkRadio}, Attr) ->
    Attr#attr{
        atk                      = util:round(Attr#attr.atk                  * AtkRadio / 1000),
        hp_max                   = util:round(Attr#attr.hp_max               * HpRadio / 1000)
    };
base_ratio(Radio, Attr) ->
    Attr#attr{
        atk                      = util:round(Attr#attr.atk                  * Radio / 1000),
        hp_max                   = util:round(Attr#attr.hp_max               * Radio / 1000)
    }.

%%初始化给符合条件的玩家
get_init_item(Role = #role{lev = RoleLev}) when RoleLev >= 30 ->
    case var:get_var(Role, other, ?var_other_planes_init_item, ?false) of
        ?false ->
            ItemId = ?planes_forever_rock_itemid,
            {ok, MailRole} = mail:add(Role, {?T("位面征战开启奖励"),
                ?T("亲爱的冒险者大人：\n全新的位面征战火热开启啦！！可从【主城】-【历练】-【位面征战】前往。
        为感谢大大一路上的支持，现赠与您永恒晶石*1，传说它可是能治愈神明的呢~
        最后，希望您在征战之路上继续披荆斩棘，所向披靡！！"),
                [], [{ItemId, 1}], ?mail_secret_dun, ?day_s + date:unixtime()}),
            NewRole = var:set_var(MailRole, other, ?var_other_planes_init_item, ?true),
            NewRole;
        _ ->
            Role
    end;
get_init_item(Role) ->
    Role.

%%筛选出同组优先级高的buff
filter_same_group_buff(Buffs) ->
    NewBuffIds = do_filter_same_group_buff(Buffs, [], []),
    NewBuffIds.

%%筛选同组高的buff
do_filter_same_group_buff([], BuffGroups, NormalBuffId) ->
    BuffIds = [BuffId || {_GroupId, _OldWeight, BuffId} <- BuffGroups],
    NewBuffIds = BuffIds ++ NormalBuffId,
    NewBuffIds;
do_filter_same_group_buff([BuffId | Rest], BuffGroups, NormalBuffIds) ->
    case planes_data:get_buff_group(BuffId) of
        {GroupId, Weight} ->
            case lists:keyfind(GroupId, 1, BuffGroups) of
                {GroupId, OldWeight, _OldBuffId} when Weight > OldWeight ->
                    NewBuffGroups = lists:keyreplace(GroupId, 1, BuffGroups, {GroupId, Weight, BuffId}),
                    do_filter_same_group_buff(Rest, NewBuffGroups, NormalBuffIds);
                {GroupId, _OldWeight, _OldBuffId} ->
                    do_filter_same_group_buff(Rest, BuffGroups, NormalBuffIds);
                _ ->
                    do_filter_same_group_buff(Rest, [{GroupId, Weight, BuffId} | BuffGroups], NormalBuffIds)
            end;
        _ ->
            do_filter_same_group_buff(Rest, BuffGroups, [BuffId | NormalBuffIds])
    end;
do_filter_same_group_buff(_Rest, BuffGroups, NormalBuffId) ->
    BuffIds = [BuffId || {_GroupId, _OldWeight, BuffId} <- BuffGroups],
    NewBuffIds = BuffIds ++ NormalBuffId,
    NewBuffIds.
