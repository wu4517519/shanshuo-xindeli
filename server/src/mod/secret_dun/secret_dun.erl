%%----------------------------------------------------
%% 位面
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(secret_dun).
-export([
    init/0
    ,push/2
    ,push/3
    ,moveto/2
    ,enter_dun/2
    ,enter_floor/2
%%    ,five_flush/1
    ,gm_reset/1
    ,session/2
    ,get_first_reward/2
    ,gm_pass/2
    ,gm_dun/2
    ,gm_buff/2
    ,get_formation/2
    ,get_next_update_unixtime/0
    ,zero_flush/1
    ,check_formation_pos_info/4
    ,is_open_holiday/1
    ,repair/0
    ,repair/1
    ,login/1
    ,repair_reset/1
    ,repair_reset/0
    ,get_formation/1
    ,can_skip_combat/1
]).
-include("common.hrl").
-include("role.hrl").
-include("secret_dun.hrl").
-include("map.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("home.hrl").
-include("holiday.hrl").
-include("trigger.hrl").
-include("log.hrl").
-include("var.hrl").

%% @doc 数据初始化
-spec init() -> #m_secret_dun{}.
init() ->
    Unixtime = date:unixtime(),
    #m_secret_dun{update_time = Unixtime}.

%%进入指定副本
gm_buff(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{buffs = Buffs}}, BuffId) ->
    NewBuffs = [BuffId | Buffs],
    NewSecretDun = SecretDun#m_secret_dun{buffs = NewBuffs},
    NewRole = Role#role{m_secret_dun = NewSecretDun},
    {ok, NewRole}.


%%进入指定副本
gm_dun(Role, DunId) ->
    case enter_dun(Role, DunId) of
        {ok, NewRole} ->
            {ok, NewRole};
        _ ->
            {ok, Role}
    end.

%%gm通关
gm_pass(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{dun_ids = DunIds}}, Id) ->
    NewDunIds = [Id | DunIds],
    NewSecretDun = SecretDun#m_secret_dun{dun_ids = NewDunIds},
    NewRole = Role#role{m_secret_dun = NewSecretDun},
    push(NewRole, 23100),
    NewRole.

%%gm重置
gm_reset(Role = #role{m_secret_dun = SecretDun}) ->
    Now = date:unixtime(),
    NewSecretDun = SecretDun#m_secret_dun{dun_id = 0, dun_floor = 1, floor_list = [], update_time = Now, partners_hp_radio = [], val = 0, max_val = 0, bag = [], buffs = [], bag_next_id = 1, session_ids = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}},
    NewRole = Role#role{m_secret_dun = NewSecretDun},
    push(NewRole, 23100),
    secret_dun_bag:push(NewRole, 23112),
    NewRole.

%% @doc 登录修复
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{dun_ids = DunIds, reward_dun_ids = RewardDunIds}}) ->
%%    {ok, NewRole} = repair(Role),
%%    {ok, NewRole1} = repair_reset(NewRole),
%%    {ok, NewRole2} = repair_zero(NewRole1),
    AllRewardDunIds = secret_dun_data:get_all_id(),
    NewRole1 =
        case get_all_reward_list(DunIds, RewardDunIds, AllRewardDunIds, []) of
            [] ->
                Role;
            RewardList when is_list(RewardList) ->
                {Assets, Items} = format:split_assets_items(RewardList),
                {ok, MailRole} = mail:add(Role, {?T("位面首通奖励"),
                    ?T("亲爱的冒险者大人：\n这是您在位面中尚未领取的首通奖励，请查收。"),
                    Assets, Items, ?mail_secret_dun, ?day_s + date:unixtime()}),
                NewSecretDun = SecretDun#m_secret_dun{reward_dun_ids = AllRewardDunIds},
                NewRole = MailRole#role{m_secret_dun = NewSecretDun},
                NewRole;
            _ ->
                Role
        end,
    {ok, NewRole1}.

%% @doc 修复没有重置的玩家 2019.12.26 将5点重置改为0点重置 将时间戳小于2019.12.25 5点的玩家重置一次
repair_zero(Role = #role{name = Name, id = Id, m_secret_dun = SecretDun = #m_secret_dun{update_time = UpdateTime}}) ->
    NewRole2 =
        case UpdateTime < 1577221200 andalso UpdateTime > 0 of
            true ->
                Now = date:unixtime(),
                NewSecretDun = SecretDun#m_secret_dun{dun_id = 0, dun_floor = 1, floor_list = [], update_time = Now, partners_hp_radio = [], val = 0, max_val = 0, bag = [], buffs = [], bag_next_id = 1, session_ids = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}},
                ?INFO("位面重置玩家名字~ts， Id:~w ", [Name, Id]),
                NewRole = Role#role{m_secret_dun = NewSecretDun},
                NewRole1 = var:set_var(NewRole, other, ?var_other_secret_dun_last_update_time, UpdateTime),
                NewRole1;
            _ ->
                Role
        end,
    push(NewRole2, 23100),
    secret_dun_bag:push(NewRole2, 23112),
    {ok, NewRole2}.

%% @doc 强制重置1到6服位面数据 2019.12.19
repair() ->
    role_group:apply(world, {?MODULE, repair, []}).
repair(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{dun_id = DunId}}) ->
    Flag = var:get_var(Role, other, ?var_other_secret_dun_repair, ?false),
    NewRole =
    case DunId =:= 0 of
        true ->
            Role;
        _ ->
            case Flag =:= ?false of
                true ->
                    Now = date:unixtime(),
                    NewSecretDun = SecretDun#m_secret_dun{dun_id = 0, dun_floor = 1, floor_list = [], update_time = Now, partners_hp_radio = [], val = 0, max_val = 0, bag = [], buffs = [], bag_next_id = 1, session_ids = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}},
                    Role#role{m_secret_dun = NewSecretDun};
                _ ->
                    Role
            end
    end,
    push(NewRole, 23100),
    secret_dun_bag:push(NewRole, 23112),
    NewRole1 = var:set_var(NewRole, other, ?var_other_secret_dun_repair, ?true),
    {ok, NewRole1}.

%% @doc 重置全服位面数据 2019.12.20
repair_reset() ->
    role_group:apply(world, {?MODULE, repair_reset, []}).
repair_reset(Role = #role{name = Name, id = Id, m_secret_dun = SecretDun = #m_secret_dun{update_time = UpdateTime}}) ->
    Flag = var:get_var(Role, other, ?var_other_secret_dun_repair2, ?false),
    NewRole1 =
        case UpdateTime < 1576789200 andalso UpdateTime > 0 of
            true ->
                case Flag =:= ?false of
                    true ->
                        Now = date:unixtime(),
                        NewSecretDun = SecretDun#m_secret_dun{dun_id = 0, dun_floor = 1, floor_list = [], update_time = Now, partners_hp_radio = [], val = 0, max_val = 0, bag = [], buffs = [], bag_next_id = 1, session_ids = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}},
                        ?INFO("位面重置玩家名字~ts， Id:~w ", [Name, Id]),
                        NewRole = Role#role{m_secret_dun = NewSecretDun},
                        var:set_var(NewRole, other, ?var_other_secret_dun_repair2, ?true);
                    _ ->
                        Role
                end;
            _ ->
                Role
        end,
    push(NewRole1, 23100),
    secret_dun_bag:push(NewRole1, 23112),
    {ok, NewRole1}.

%% @doc 0点刷新位面
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{update_time = LastTime, dun_id = DunId, val = Val, max_val = MaxVal}}) ->
    case check_update_time(LastTime) of
        ok ->
            Now = date:unixtime(),
            NewSecretDun = SecretDun#m_secret_dun{dun_id = 0, dun_floor = 1, floor_list = [], update_time = Now, partners_hp_radio = [], val = 0, max_val = 0, bag = [], buffs = [], bag_next_id = 1, session_ids = [], load_partners = [], load_partners_next_id = 1, dun_power = 0, formation = {1, [], 0}},
            NewRole = Role#role{m_secret_dun = NewSecretDun},
            push(NewRole, 23100),
            secret_dun_bag:push(NewRole, 23112),
            NewRole1 =
            case DunId > 0 of
                true ->
                    {ok, MailRole} = mail:add(NewRole, {?T("位面征战重置通知"), ?T("尊敬的冒险者，位面征战玩法已重置，大量征战勋章和英雄碎片等你来获取！"), [], [], ?mail_secret_dun, ?day_s + date:unixtime()}),
                    MailRole;
                _ ->
                    NewRole
            end,
            log:save(custom, {NewRole1, <<"位面探险"/utf8>>, [{msg, util:fbin(?LS("副本id~w达成率~w"), [DunId, round(Val / max(1, MaxVal) * 100)])}]}),
            NewRole2 = var:set_var(NewRole1, other, ?var_other_secret_dun_last_update_time, LastTime),
            {ok, NewRole2};
        _ ->
            push(Role, 23100),
            {ok, Role}
    end.


%% @doc 推送基本信息
-spec push(#role{}, pos_integer()) -> ok.
push(Role = #role{m_secret_dun = #m_secret_dun{dun_id = DunId, dun_ids = DunIds, val = Val, max_val = MaxVal, reward_dun_ids = RewardDunIds}, m_home = #m_home{look_id = LookId, look_list = LookList}}, Code = 23100) ->
    SelectIds = get_select_ids(Role),
    NextUpdateUnixtime = get_next_update_unixtime(),
    CanRewardDunIds = DunIds -- RewardDunIds,
    IsHoliday = is_open_holiday(Role),
    sys_conn:pack_send(Code, {DunId, Val, MaxVal, SelectIds, RewardDunIds, CanRewardDunIds, NextUpdateUnixtime, LookId, IsHoliday, LookList}),
    ok;
push(Role = #role{m_secret_dun = #m_secret_dun{dun_id = DunId, dun_ids = DunIds, val = Val, max_val = MaxVal, reward_dun_ids = RewardDunIds}}, Code = 23100) ->
    SelectIds = get_select_ids(Role),
    NextUpdateUnixtime = get_next_update_unixtime(),
    CanRewardDunIds = DunIds -- RewardDunIds,
    IsHoliday = is_open_holiday(Role),
    sys_conn:pack_send(Code, {DunId, Val, MaxVal, SelectIds, RewardDunIds, CanRewardDunIds, NextUpdateUnixtime, 0, IsHoliday, []}),
    ok;
push(#role{m_secret_dun = #m_secret_dun{dun_floor = Floor, floor_list = FloorList}}, Code = 23101) ->
    case lists:keyfind(Floor, #secret_floor.floor, FloorList) of
        #secret_floor{tile_list = TileList, map_id = MapId, index = Index, walk_tile = WalkTile} ->
            sys_conn:pack_send(Code, {Floor, Index, MapId, TileList, WalkTile});
        _ ->
            sys_conn:pack_send(Code, {Floor, 0, 0, [], []})
    end,
    ok;
push(#role{partner_bag = #partner_bag{partner_list = PartnerList}, m_secret_dun = #m_secret_dun{load_partners = LoadPartnerList, partners_hp_radio = PartnerHpRadio}}, Code = 23115) ->
    PushList1 = push_23115_load(LoadPartnerList, PartnerHpRadio, []),
    {LimitLev, LimitStar, LimitBreak} = ?filter_condition,
    PushList2 = push_23115_own(PartnerList, PartnerHpRadio, LimitLev, LimitStar, LimitBreak, []),
    PushList3 = PushList1 ++ PushList2,
    sys_conn:pack_send(Code, {PushList3}),
    ok;
push(#role{m_secret_dun = #m_secret_dun{buffs = Buffs}}, Code = 23118) ->
    sys_conn:pack_send(Code, {Buffs}),
    ok;
push(_, Code) ->
    ?ERR("协议发送错误~w",[Code]),
    ok.

%% @doc 推送基本信息
-spec push(#role{}, pos_integer(), tuple()) -> ok.
push(#role{}, Code = 23102, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 23107, {LoadPartnerList}) ->
    Data = client_23107(LoadPartnerList, []),
    sys_conn:pack_send(Code, {Data}),
    ok;
push(#role{}, Code = 23108, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{m_secret_dun = #m_secret_dun{buffs = Buffs, formation = {_, PosInfo, _}, load_partners = LoadPartners}, partner_bag = #partner_bag{partner_list = PartnerList}}, Code = 23109,
    {Rid, SrvId, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, StrengthRadio}) ->
    PushPartners = get_formation_partner(PosInfo, PartnerList, LoadPartners, []),
    {PushPartners1, PushBuffs} = calc_buff_power(Buffs, PushPartners, []),
    PushPower = lists:sum([PPower || #partner{power = PPower} <- PushPartners1]),
    PushPower2 = lists:sum([PPower2 || #load_partner{power = PPower2} <- PushPartners1]),
    sys_conn:pack_send(Code, {PushPower + PushPower2, PushBuffs, Rid, SrvId, Name, Face, Lev, ExpendPower, FormationType, PList, Sprites, HallowsId, SpriteLev, StrengthRadio}),
    ok;
push(#role{}, Code = 23110, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 23111, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{m_secret_dun = #m_secret_dun{load_partners = LoadPartners}}, Code = 23116, Pos) ->
    LoadPartner1 =
    case lists:keyfind(Pos, #load_partner.pos, LoadPartners) of
        LoadPartner = #load_partner{} ->
            LoadPartner;
        _ ->
            #load_partner{}
    end,
    [Data] = client_23107([LoadPartner1], []),
    sys_conn:pack_send(Code, {Data}),
    ok;
push(#role{}, Code = 23119, PushList) ->
    PushList1 = push_23119(PushList, []),
    sys_conn:pack_send(Code, {PushList1}),
    ok;
push(#role{partner_bag = #partner_bag{partner_list = PartnerList}, m_secret_dun = #m_secret_dun{buffs = Buffs, load_partners = LoadPartners}}, Code = 23120, PushIds) ->
    PushPartners = get_23120_partners(PartnerList, LoadPartners, PushIds, []),
    {PushPartners1, _PushBuffs} = calc_buff_power(Buffs, PushPartners, []),
    PushPower1 = lists:sum([PPower1 || #partner{power = PPower1} <- PushPartners1]),
    PushPower2 = lists:sum([PPower2 || #load_partner{power = PPower2} <- PushPartners1]),
    sys_conn:pack_send(Code, {PushPower1 + PushPower2}),
    ok;
push(_, Code, _) ->
    ?ERR("协议发送错误~w",[Code]),
    ok.

%% @doc 获取阵法信息
-spec get_formation(#role{}, pos_integer()) -> tuple().
get_formation(Role = #role{m_secret_dun = #m_secret_dun{partners_hp_radio = PartnerHpRadio}, partner_bag = #partner_bag{partner_list = PartnerList}}, SysType) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, SysType),
    DiePIds = [PId || {PId, 0} <- PartnerHpRadio],
    NewPosInfo = filter_formation(PosInfo, DiePIds, PartnerList, []),
    {FormationType, NewPosInfo, HallowsId}.

%% @doc 获得首通奖励
-spec get_first_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
get_first_reward(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{dun_ids = DunIds, reward_dun_ids = RewardDunIds}}, DunId) ->
    case check_first_reward_cond(DunIds, RewardDunIds, DunId) of
        {ok, RewardList} ->
            Gain = format:val_to_gain(RewardList, secret_dun),
            case role_gain:do_notice(Role, Gain) of
                {ok, GainRole} ->
                    NewRewardDunIds = [DunId | RewardDunIds],
                    NewSecretDun = SecretDun#m_secret_dun{reward_dun_ids = NewRewardDunIds},
                    NewRole = GainRole#role{m_secret_dun = NewSecretDun},
                    {ok, NewRole};
                _ ->
                    {false, ?T("获得首通奖励失败")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 进入副本
-spec enter_dun(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
enter_dun(Role = #role{m_secret_dun = #m_secret_dun{dun_id = 0}, max_power = MaxPower}, Id) ->
    case check_enter_dun_cond([limit_id, lev, power], Id, Role) of
        ok ->
            case create_all_floor(Role, Id) of
                NewRole = #role{m_secret_dun = SecretDun = #m_secret_dun{dun_id = DunId, dun_floor = Floor}} ->
                    NewSecretDun = SecretDun#m_secret_dun{dun_power = MaxPower},
                    NewRole1 = NewRole#role{m_secret_dun = NewSecretDun},
                    push(NewRole1, 23100),
                    NewRole2 = session(NewRole1, {DunId, Floor}),
                    log:save(join, {NewRole2, ?LS("位面探险"), util:fbin(?LS("进入位面探险副本-~w"), [DunId])}),
                    LogName =
                    case secret_dun_data:get_dun_name({DunId, Floor}) of
                        undefined ->
                            ?T("极冰雪原");
                        Name ->
                            Name
                    end,
                    log:save(join, {NewRole2, ?LS("位面探险"), util:fbin(?LS("~ts-~w"), [LogName, Floor])}),
                    log:save(task, {NewRole2, 0, DunId, util:fbin(?LS("进入位面探险副本-~w"), [DunId]), 101, ?LS("位面探险通关"), ?LS("位面探险通关")}),
                    log:save(task, {NewRole2, 0, DunId, util:fbin(?LS("进入位面探险副本-~w"), [Floor]), 101, ?LS("位面探险通关"), util:fbin(?LS("任务对应层数-~w"), [Floor])}),
                    NewRole3 = var:set_var(NewRole2, other, ?var_other_secret_dun_drama, ?true),
                    {ok, NewRole3};
                {false, Reason} ->
                    {false, Reason}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("进入失败")}
    end;
enter_dun(Role = #role{m_secret_dun = #m_secret_dun{dun_id = Id, dun_floor = Floor, floor_list = FloorList}}, Id) ->
    case check_enter_dun_cond([limit_id, lev, power], Id, Role) of
        ok ->
            case lists:keyfind(Floor, #secret_floor.floor, FloorList) of
                #secret_floor{} ->
                    push(Role, 23100),
                    NewRole = session(Role, {Id, Floor}),
                    {ok, NewRole};
                _ ->
                    {false, ?T("没有该层的数据")}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("进入失败")}
    end;
enter_dun(_, _) ->
    {false, ?T("不能进入该副本")}.


%% @doc 进入层数
-spec enter_floor(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
enter_floor(#role{m_secret_dun = #m_secret_dun{dun_id = 0}}, _) ->
    {false, ?T("当前没有选择副本")};
%%enter_floor(#role{m_secret_dun = #m_secret_dun{dun_floor = Floor}}, Floor) ->
%%    {false, ?T("你已在当前层")};
enter_floor(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{dun_id = DunId, floor_list = FloorList}}, Floor) ->
    case lists:keyfind(Floor, #secret_floor.floor, FloorList) of
        #secret_floor{} ->
            NewSecretDun = SecretDun#m_secret_dun{dun_floor = Floor},
            NewRole = Role#role{m_secret_dun = NewSecretDun},
            push(NewRole, 23101),
            NewRole1 = session(NewRole, {DunId, Floor}),
            {ok, NewRole1};
        _ ->
            {false, ?T("没有该层的数据")}
    end.

%% @doc 移动进入指定格子
-spec moveto(#role{}, pos_integer()) -> ok | {false, binary()} | {ok, #role{}}.
moveto(#role{m_secret_dun = #m_secret_dun{dun_id = 0}}, _) ->
    {false, ?T("无法操作")};
moveto(Role = #role{m_secret_dun = MSecretDun = #m_secret_dun{dun_floor = NowFloor, floor_list = FloorList}}, ToIndex) ->
    case lists:keyfind(NowFloor, #secret_floor.floor, FloorList) of
        #secret_floor{index = ToIndex} ->
            {false, ?T("你已在这个格子")};
        SecretFloor = #secret_floor{tile_list = TileList, index = Index, walk_tile = WalkTile} ->
            case secret_dun_tile:check_moveto(Index, ToIndex) of
                true ->
                    case lists:keyfind(ToIndex, #secret_tile.index, TileList) of
                        #secret_tile{is_walk = ?secret_tile_block} ->
                            {false, ?T("目标格子不能进入")};
                        #secret_tile{is_hide = ?true} ->
                            {false, ?T("目标格子不能进入")};
                        #secret_tile{status = Status, evtid = EvtId, platform = Platform} ->
                            Flag =
                                case Status of
                                    ?secret_tile_status_doing ->
                                        case secret_dun_data:get_evt(EvtId) of
                                            #evt_data{type = ?secret_dun_event_platform} when Platform =:= ?true ->
                                                ?false;
                                            _ ->
                                                case secret_dun_data:get_event_walk(EvtId) of
                                                    ?false ->
                                                        ?false;
                                                    _ ->
                                                        ?true
                                                end
                                        end;
                                    _ ->
                                        ?true
                                end,
                            case Flag of
                                ?false ->
                                    {false, ?T("目标格子不能进入")};
                                _ ->
                                    NewWalkTile =
                                        case lists:member(ToIndex, WalkTile) of
                                            true ->
                                                WalkTile;
                                            _ ->
                                                [ToIndex | WalkTile]
                                        end,
                                    NewSecretFloor = SecretFloor#secret_floor{index = ToIndex, walk_tile = NewWalkTile},
                                    NewFloorList = lists:keyreplace(NowFloor, #secret_floor.floor, FloorList, NewSecretFloor),
                                    NRole = Role#role{m_secret_dun = MSecretDun#m_secret_dun{floor_list = NewFloorList}},
                                    {ok, NRole}
                            end;
                        _ ->
                            {false, ?T("目标格子不存在")}
                    end;
                _ ->
                    {false, ?T("格子非法进入")}
            end;
        _ ->
            {false, ?T("没有该层的信息")}
    end.

%% @doc 检测是否有第一次对话
-spec session(#role{}, tuple() | pos_integer()) -> #role{}.
session(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{session_ids = SessionIds}}, Condition) ->
    case secret_dun_data:get_session([Condition]) of
        Id when is_integer(Id) ->
            case lists:member(Id, SessionIds) of
                true ->
                    Role;
                _ ->
                    NewSessionIds = [Id | SessionIds],
                    NewSecretDun = SecretDun#m_secret_dun{session_ids = NewSessionIds},
                    NewRole = Role#role{m_secret_dun = NewSecretDun},
                    push(NewRole, 23111, {Id}),
                    NewRole
            end;
        _ ->
            Role
    end.

%% @doc 得到下一次刷新时间戳
-spec get_next_update_unixtime() -> integer().
get_next_update_unixtime() ->
    StartUnixtime = ?start_unixtime,
    Now = date:unixtime(),
    case StartUnixtime < Now of
        true ->
            UpdateDay = ?update_day,
            DiffDay = date:day_diff(StartUnixtime, Now),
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

%% @doc 是否活动期间
-spec is_open_holiday(#role{}) -> integer().
is_open_holiday(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7009_rank_secret_dun, ?hd_97009_rank_secret_dun, ?hd_997009_rank_secret_dun]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end.

%% @doc 得到战斗事件自己方的阵容
get_formation(Role = #role{m_secret_dun = #m_secret_dun{formation = {FormationType, PosInfo, HId}, partners_hp_radio = PartnerHpRadio}, partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    case PosInfo of
        [] ->
            #formation_sys{type = SysFormationType, pos_info = SysPosInfo, hallows_id = SysHallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_CHAPTER),
            NewSysPosInfo = [{Pos, Id, 0} || #formation_pos{pos = Pos, id = Id} <- SysPosInfo],
            NewSysPosInfo1 = filter_sys_formation_pos_info(NewSysPosInfo, PartnerHpRadio, PartnerList, []),
            {SysFormationType, NewSysPosInfo1, SysHallowsId};
        _ ->
            NewPosInfo = filter_formation_pos_info(PosInfo, PartnerHpRadio, []),
            {FormationType, NewPosInfo, HId}
    end.

%% @doc 判断是否能跳过战斗
-spec can_skip_combat(#role{}) -> true | {false, binary()}.
can_skip_combat(#role{lev = Lev}) ->
    LimitLev = ?skip_battle_lev,
    case Lev >= LimitLev of
        true -> true;
        _ -> {false, ?T("等级不够，不能跳过战斗")}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%检查进入副本条件
check_enter_dun_cond([], _, _) -> ok;
check_enter_dun_cond([limit_id | Rest], Id, Role = #role{m_secret_dun = #m_secret_dun{dun_ids = Ids}}) ->
    LimitIds = secret_dun_data:get_limit_id(Id),
    case LimitIds -- Ids of
        [] ->
            check_enter_dun_cond(Rest, Id, Role);
        _ ->
            {false, ?T("该副本未通关")}
    end;
check_enter_dun_cond([lev | Rest], Id, Role = #role{lev = Lev}) ->
    case secret_dun_data:get_limit_lev(Id) of
        LimitLev when is_integer(LimitLev), Lev >= LimitLev ->
            check_enter_dun_cond(Rest, Id, Role);
        _ ->
            {false, ?T("等级不够")}
    end;
check_enter_dun_cond([power | Rest], Id, Role = #role{max_power = MaxPower}) ->
    case secret_dun_data:get_limit_power(Id) of
        LimitPower when is_integer(LimitPower), MaxPower >= LimitPower ->
            check_enter_dun_cond(Rest, Id, Role);
        _ ->
            {false, ?T("战力不够")}
    end;
check_enter_dun_cond(_, _, _) ->
    {false, ?T("参数错误")}.

%%检测是否可以刷新
check_update_time(LastTime) ->
    StartUnixtime = ?start_unixtime,
    Now = date:unixtime(),
    case StartUnixtime < Now of
        true ->
            UpdateDay = ?update_day,
            DiffDay = date:day_diff(StartUnixtime, Now),
            LastUpdateDay = DiffDay rem UpdateDay,
            LastUpdateTime =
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
            end,
            case LastTime < LastUpdateTime of
                true ->
                    ok;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%%生成全部层数数据
create_all_floor(Role, Id) ->
    AllFloor = [{DunId, Floor} || {DunId, Floor} <- secret_dun_data:get_all_dun(), DunId =:= Id],
    case create_all_floor1(Role, AllFloor) of
        NewRole = #role{m_secret_dun = SecretDun} ->
            MaxVal = secret_dun_data:get_dun_max_val(Id),
%%            MaxVal = get_max_val(FloorList),
            NewSecretDun = SecretDun#m_secret_dun{dun_id = Id, dun_floor = 1, val = 0, max_val = MaxVal},
            NewRole1 = NewRole#role{m_secret_dun = NewSecretDun},
            NewRole1;
        {false, Reason} ->
            {false, Reason}
    end.
create_all_floor1(Role, []) ->
    Role;
create_all_floor1(Role, [{Id, Floor} | Rest]) ->
    case create_floor(Role, {Id, Floor}) of
        {ok, NewRole} ->
            create_all_floor1(NewRole, Rest);
        {false, Reason} ->
            {false, Reason}
    end;
create_all_floor1(_, _) ->
    {false, ?T("生成副本数据错误")}.


%%初始化层数（格子初始化，事件初始化）
create_floor(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{floor_list = FloorList, dun_ids = DunIds}}, {Id, Floor}) ->
    case secret_dun_data:get_dun({Id, Floor}) of
        MapsData when is_list(MapsData) ->
            NewMapId =
            case lists:member(Id, DunIds) of
                true ->
                    {MapId, _} = util:rand_list(MapsData, 2),
                    MapId;
                _ ->
                    case secret_dun_data:get_first_map_id({Id, Floor}) of
                        FirstMapId when is_integer(FirstMapId) ->
                            FirstMapId;
                        _ ->
                            {MapId, _} = util:rand_list(MapsData, 2),
                            MapId
                    end
            end,
            case map_data:get(NewMapId) of
                #map_data{tile_res_list = ResList} ->
                    case create_floor1(Floor, NewMapId, ResList) of
                        NewFloor = #secret_floor{} ->
                            NewFloorList = lists:keystore(Floor, #secret_floor.floor, FloorList, NewFloor),
                            NewSecretDun = SecretDun#m_secret_dun{floor_list = NewFloorList},
                            NewRole = Role#role{m_secret_dun = NewSecretDun},
                            {ok, NewRole};
                        {false, Reason} ->
                            {false, Reason}
                    end;
                _ ->
                    {false, ?T("没有该地图的数据")}
            end;
        _ ->
            {false, ?T("没有该副本的数据")}
    end.


%%生成层数地图数据
create_floor1(Floor, MapId, ResList) ->
    case map_data_walkable:get(MapId) of
        WalkData when is_list(WalkData) ->
            case map_data_tile_res:get(MapId) of
                ResData when is_list(ResData) ->
                    TitleList = get_title_list(WalkData, ResData, ResList),
                    case lists:keyfind(?true, #secret_tile.is_born, TitleList) of
                        #secret_tile{index = Index} ->
                            #secret_floor{floor = Floor, map_id = MapId, tile_list = TitleList, index = Index, walk_tile = [Index]};
                        _ ->
                            {false, ?T("没有出生点")}
                    end;
                _ ->
                    {false, ?T("没有该地图数据")}
            end;
        _ ->
            {false, ?T("没有该地图数据")}
    end.

%%初始化该层格子信息
get_title_list(WalkData, ResData, ResList) ->
    Y = 1,
    TitleList = [],
    put(secret_dun_title,[]),
    get_title_list1(WalkData, ResData, ResList, Y, TitleList).

%%遍历Y坐标
get_title_list1([], [], _, _, TitleList) ->
    TitleList;
get_title_list1([WalkY | WalkRest], [ResY | ResRest], ResList, Y, TitleList) ->
    X = 1,
    NewTitleList = get_title_list2(WalkY, ResY, ResList, Y, X, TitleList),
    get_title_list1(WalkRest, ResRest, ResList, Y + 1, NewTitleList);
get_title_list1(_, _, _, _, TitleList) ->
    TitleList.

%%遍历X坐标
get_title_list2([], [], _, _, _, TitleList) ->
    TitleList;
get_title_list2([?walk_blank | WalkRest], [_ResType | ResRest], ResList, Y, X, TitleList) ->
    get_title_list2(WalkRest, ResRest, ResList, Y, X + 1, TitleList);
get_title_list2([Res | WalkRest], [ResType | ResRest], ResList, Y, X, TitleList) when Res > 1 ->
    Index = secret_dun_tile:tileIndex({X, Y}),
    Title =
        case maps_util:keyfind(ResList, id, ResType) of
            {ok, #{id := ResType, evtid := EvtGroupId, list := List}} ->
                ResId = util:rand_list(List),
                case secret_dun_data:get_events(EvtGroupId) of
                    EvtList when is_list(EvtList) ->
                        create_title(EvtGroupId, Index, ?secret_tile_walk, ResId, TitleList, EvtList);
                    _ ->
                        #secret_tile{index = Index, is_walk = ?secret_tile_walk, status = ?secret_tile_status_blank, evtid = 0, res_id = ResId}
                end;
            _ ->
                #secret_tile{index = Index, is_walk = ?secret_tile_walk, status = ?secret_tile_status_blank, evtid = 0, res_id = 0}
        end,
    NewTitleList = [Title | TitleList],
    get_title_list2(WalkRest, ResRest, ResList, Y, X + 1, NewTitleList);
get_title_list2([_ | WalkRest], [ResType | ResRest], ResList, Y, X, TitleList) ->
    Index = secret_dun_tile:tileIndex({X, Y}),
    Title =
        case maps_util:keyfind(ResList, id, ResType) of
            {ok, #{id := ResType, evtid := EvtGroupId, list := List}} ->
                ResId = util:rand_list(List),
                case secret_dun_data:get_events(EvtGroupId) of
                    EvtList when is_list(EvtList) ->
                        create_title(EvtGroupId, Index, ?secret_tile_block, ResId, TitleList, EvtList);
                    _ ->
                        #secret_tile{index = Index, is_walk = ?secret_tile_block, status = ?secret_tile_status_blank, evtid = 0, res_id = ResId}
                end;
            _ ->
                #secret_tile{index = Index, is_walk = ?secret_tile_block, status = ?secret_tile_status_blank, evtid = 0, res_id = 0}
        end,
    NewTitleList = [Title | TitleList],
    get_title_list2(WalkRest, ResRest, ResList, Y, X + 1, NewTitleList);
get_title_list2(_, _, _, _, _, TitleList) ->
    TitleList.

%%生成格子事件
create_title(EvtGroupId, Index, IsWalk, ResId, TitleList, EvtList) ->
    case util:rand_list(EvtList, 2) of
        NowEvtData = {EvtId, _, LimitNum} ->
            case secret_dun_data:get_evt(EvtId) of
                #evt_data{type = ?secret_dun_event_blank} ->
                    #secret_tile{index = Index, is_walk = IsWalk, status = ?secret_tile_status_blank, evtid = 0, res_id = ResId};
                #evt_data{type = Type, ext = Ext} ->
                    LimitTitleList1 =
                        case get(secret_dun_title) of
                            LimitTitleList when is_list(LimitTitleList) ->
                                LimitTitleList;
                            _ ->
                                []
                        end,
                    NowNum = length([1 || {LimitTitleGroupId, LimitTitleEvtId} <- LimitTitleList1, LimitTitleGroupId =:= EvtGroupId, LimitTitleEvtId =:= EvtId]),
                    case NowNum < LimitNum of
                        true ->
                            put(secret_dun_title, [{EvtGroupId, EvtId}| LimitTitleList1]),
                            case Type of
                                ?secret_dun_event_born ->
                                    #secret_tile{index = Index, is_walk = IsWalk, status = ?secret_tile_status_doing, evtid = EvtId, res_id = ResId, is_born = ?true};
                                ?secret_dun_event_platform ->
                                    Platform =
                                    case Ext of
                                        [Flag] when Flag =:= ?true orelse ?false ->
                                            Flag;
                                        _ ->
                                            ?false
                                    end,
                                    #secret_tile{index = Index, is_walk = IsWalk, status = ?secret_tile_status_doing, evtid = EvtId, res_id = ResId, platform = Platform};
                                _ ->
                                    #secret_tile{index = Index, is_walk = IsWalk, status = ?secret_tile_status_doing, evtid = EvtId, res_id = ResId}
                            end;
                        _ ->
                            create_title(EvtGroupId, Index, IsWalk, ResId, TitleList, EvtList -- [NowEvtData])
                    end;
                _ ->
                    #secret_tile{index = Index, is_walk = IsWalk, status = ?secret_tile_status_blank, evtid = 0, res_id = ResId}
            end;
        _ ->
            #secret_tile{index = Index, is_walk = IsWalk, status = ?secret_tile_status_blank, evtid = 0, res_id = ResId}
    end.

%%得到最大通关值
get_max_val(FloorList) ->
    get_max_val1(FloorList, 0).
get_max_val1([], OldMaxVal) ->
    OldMaxVal;
get_max_val1([#secret_floor{tile_list = TitleList} | Rest], OldMaxVal) ->
    NewMaxVal = get_max_val2(TitleList, OldMaxVal),
    get_max_val1(Rest, NewMaxVal);
get_max_val1(_, OldMaxVal) ->
    OldMaxVal.
get_max_val2([], OldMaxVal) ->
    OldMaxVal;
get_max_val2([#secret_tile{evtid = EvtId} | Rest], OldMaxVal) ->
    case secret_dun_data:get_event_type(EvtId) of
        Type when Type =:= ?secret_dun_event_treasure ->
            get_max_val2(Rest, OldMaxVal + 1);
        _ ->
            get_max_val2(Rest, OldMaxVal)
    end;
get_max_val2(_, OldMaxVal) ->
    OldMaxVal.

%%转换客户端数据
push_23115_own([], _, _, _, _, OldPushList) ->
    OldPushList;
push_23115_own([#partner{id = PartnerId, bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, power = Power, use_skin = UseSkin} | Rest], PartnerHpRadio, LimitLev, LimitStar, LimitBreak, OldPushList) ->
    case Lev >= LimitLev andalso Star >= LimitStar andalso BreakLev >= LimitBreak of
        true ->
            case lists:keyfind(PartnerId, 1, PartnerHpRadio) of
                {_, Radio} ->
                    Push = {0, PartnerId, Bid, Lev, Star, Power, Radio, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]},
                    push_23115_own(Rest, PartnerHpRadio, LimitLev, LimitStar, LimitBreak, [Push | OldPushList]);
                _ ->
                    Push = {0, PartnerId, Bid, Lev, Star, Power, 100, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]},
                    push_23115_own(Rest, PartnerHpRadio, LimitLev, LimitStar, LimitBreak, [Push | OldPushList])
            end;
        _ ->
            push_23115_own(Rest, PartnerHpRadio, LimitLev, LimitStar, LimitBreak, OldPushList)
    end;
push_23115_own(_, _, _, _, _, OldPushList) ->
    OldPushList.

%%转换客户端数据
push_23115_load([], _, OldPushList) ->
    OldPushList;
push_23115_load([#load_partner{pos = PartnerId, bid = Bid, lev = Lev, star = Star, use_skin = UseSkin, power = Power} | Rest], PartnerHpRadio, OldPushList) ->
    case lists:keyfind({PartnerId, <<>>}, 1, PartnerHpRadio) of
        {_, Radio} ->
            Push = {1, PartnerId, Bid, Lev, Star, Power, Radio, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]},
            push_23115_load(Rest, PartnerHpRadio, [Push | OldPushList]);
        _ ->
            Push = {1, PartnerId, Bid, Lev, Star, Power, 100, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]},
            push_23115_load(Rest, PartnerHpRadio, [Push | OldPushList])
    end;
push_23115_load(_, _, OldPushList) ->
    OldPushList.

%%检测首通奖励的条件
check_first_reward_cond(DunIds, RewardDunIds, DunId) ->
    case lists:member(DunId, DunIds) of
        true ->
            case lists:member(DunId, RewardDunIds) of
                true ->
                    {false, ?T("你已经领取过该奖励了")};
                _ ->
                    case secret_dun_data:get_first_reward(DunId) of
                        RewardList when is_list(RewardList) ->
                            {ok, RewardList};
                        _ ->
                            {false, ?T("没有该奖励的数据")}
                    end
            end;
        _ ->
            {false, ?T("还未通关，不能领取该奖励")}
    end.


%%转换23119客户端信息
push_23119([], PushList) ->
    PushList;
push_23119([{PartnerId, Radio} | Rest], PushList) when is_integer(PartnerId) ->
    push_23119(Rest, [{0, PartnerId, Radio} | PushList]);
push_23119([{{PartnerId, _}, Radio} | Rest], PushList) ->
    push_23119(Rest, [{1, PartnerId, Radio} | PushList]);
push_23119(_, PushList) ->
    PushList.

%%计算Buff加成战力和统计Buff
calc_buff_power([], PushPartners, PushBuffs) ->
    {PushPartners, PushBuffs};
calc_buff_power([BuffId | Rest], PushPartners, PushBuffs) ->
    case secret_dun_data:get_buff_client(BuffId) of
        {Quality, Radio} ->
            NewPushBuffs =
                case lists:keyfind(Quality, 1, PushBuffs) of
                    {Quality, OldNum} ->
                        lists:keyreplace(Quality, 1, PushBuffs,  {Quality, OldNum + 1});
                    _ ->
                        [{Quality, 1} | PushBuffs]

                end,
            case secret_dun_data:get_buff(BuffId) of
                {Range, _} ->
                    NewPartners = calc_partner_power(PushPartners, Range, Radio, []),
                    calc_buff_power(Rest, NewPartners, NewPushBuffs);
                _ ->
                    calc_buff_power(Rest, PushPartners, NewPushBuffs)
            end;
        _ ->
            calc_buff_power(Rest, PushPartners, PushBuffs)
    end;
calc_buff_power(_, PushPartners, PushBuffs) ->
    {PushPartners, PushBuffs}.

%%计算Buff加成后英雄的战力
calc_partner_power([], _, _, NewPartnerList) ->
    NewPartnerList;
calc_partner_power([Partner = #partner{camp_type = CampType, bid = BaseId, type = CareerType, power = Power} | Rest], Range, Radio, NewPartnerList) ->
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
            NewPower = round((1 + Radio / 1000) * Power),
            NewPartner = Partner#partner{power = NewPower},
            calc_partner_power(Rest, Range, Radio, [NewPartner | NewPartnerList]);
        _ ->
            calc_partner_power(Rest, Range, Radio, [Partner | NewPartnerList])
    end;
calc_partner_power([Partner = #load_partner{bid = BaseId, power = Power} | Rest], Range, Radio, NewPartnerList) ->
    #partner_base_data{camp_type = CampType, type = CareerType} = partner_data:get_base(BaseId),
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
            NewPower = round((1 + Radio / 1000) * Power),
            NewPartner = Partner#load_partner{power = NewPower},
            calc_partner_power(Rest, Range, Radio, [NewPartner | NewPartnerList]);
        _ ->
            calc_partner_power(Rest, Range, Radio, [Partner | NewPartnerList])
    end;
calc_partner_power(_, _, _, NewPartnerList) ->
    NewPartnerList.


%%得到阵型对应的英雄数据
get_formation_partner([], _, _, PushPartners) ->
    PushPartners;
get_formation_partner([{_, Id, 0} | Rest], PartnerList, LoadPartners, PushPartners) ->
    case lists:keyfind(Id, #partner.id, PartnerList) of
        Partner = #partner{} ->
            get_formation_partner(Rest, PartnerList, LoadPartners, [Partner | PushPartners]);
        _ ->
            get_formation_partner(Rest, PartnerList, LoadPartners, PushPartners)
    end;
get_formation_partner([{_, Id, _} | Rest], PartnerList, LoadPartners, PushPartners) ->
    case lists:keyfind(Id, #load_partner.pos, LoadPartners) of
        Partner = #load_partner{} ->
            get_formation_partner(Rest, PartnerList, LoadPartners, [Partner | PushPartners]);
        _ ->
            get_formation_partner(Rest, PartnerList, LoadPartners, PushPartners)
    end;
get_formation_partner(_, _, _, PushPartners) ->
    PushPartners.

%%得到推送的英雄
get_23120_partners(_, _, [], PushPartners) ->
    PushPartners;
get_23120_partners(PartnerList, LoadPartners, [{Type, Id} | Rest], PushPartners) ->
    case Type =:= 1 of
        true ->
            case lists:keyfind(Id, #load_partner.pos, LoadPartners) of
                Partner = #load_partner{} ->
                    get_23120_partners(PartnerList, LoadPartners, Rest, [Partner | PushPartners]);
                _ ->
                    get_23120_partners(PartnerList, LoadPartners, Rest, PushPartners)
            end;
        _ ->
            case lists:keyfind(Id, #partner.id, PartnerList) of
                Partner = #partner{} ->
                    get_23120_partners(PartnerList, LoadPartners, Rest, [Partner | PushPartners]);
                _ ->
                    get_23120_partners(PartnerList, LoadPartners, Rest, PushPartners)
            end
    end;
get_23120_partners(_, _, _, PushPartners) ->
    PushPartners.

%%过滤不符合条件的阵法上的英雄
filter_formation([], _, _, NewPosInfo) ->
    NewPosInfo;
filter_formation([I = #formation_pos{id = Id} | Rest], DiePIds, PartnerList, NewPosInfo) when is_integer(Id) ->
    {LimitLev, LimitStar, LimitBreak} = ?filter_condition,
    case lists:keyfind(Id, #partner.id, PartnerList) of
        #partner{lev = Lev, star = Star, break_lev = BreakLev} when Lev >= LimitLev, Star >= LimitStar, BreakLev >= LimitBreak ->
            case  lists:member(I#formation_pos.id, DiePIds) of
                true ->
                    filter_formation(Rest, DiePIds, PartnerList, NewPosInfo);
                _ ->
                    filter_formation(Rest, DiePIds, PartnerList, [I | NewPosInfo])
            end;
        _ ->
            filter_formation(Rest, DiePIds, PartnerList, NewPosInfo)
    end;
filter_formation([_ | Rest], DiePIds, PartnerList, NewPosInfo) ->
    filter_formation(Rest, DiePIds, PartnerList, NewPosInfo);
filter_formation(_, _, _, NewPosInfo) ->
    NewPosInfo.

%%23107转换成客户端数据
client_23107([], Data) ->
    Data;
client_23107([LoadPartner = #load_partner{artifacts = Artifacts, holy_eqm = HolyEqm} | Rest], Data) ->
    NewArtifacts = [{ArtifactPos, item_lib:to_cli_items3(Items)} || {ArtifactPos, Items} <- Artifacts],
    NewHolyEqm = [item_lib:to_cli_items3(HolyItems) || HolyItems <- HolyEqm],
    NewLoadPartner = LoadPartner#load_partner{artifacts = NewArtifacts, holy_eqm = NewHolyEqm},
    client_23107(Rest, [NewLoadPartner | Data]);
client_23107(_, Data) ->
    Data.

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
check_formation_pos_info_([{Pos, PId, _} | T], Role = #role{m_secret_dun = #m_secret_dun{load_partners = LoadPartners}}, L, L2) when Pos >= 1 andalso Pos =< 5 ->
    FilterL = [1 || {_, PId1, Isflag} <- L, PId1 =:= PId, Isflag =:= 1],
    case FilterL =:= [] of
        true ->
            case lists:keyfind(PId, #load_partner.pos, LoadPartners) of
                #load_partner{bid = Bid} ->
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

%%挑选可选择的副本id
get_select_ids(Role) ->
    AllIds = [Id || {Id, _} <- secret_dun_data:get_all_limit_id()],
    do_get_select_ids(Role, AllIds, []).
do_get_select_ids(_, [], SelectIds) ->
    SelectIds;
do_get_select_ids(Role, [Id | Rest], SelectIds) ->
    case check_enter_dun_cond([limit_id, lev, power], Id, Role) of
        ok ->
            do_get_select_ids(Role, Rest, [Id | SelectIds]);
        _ ->
            do_get_select_ids(Role, Rest, SelectIds)
    end;
do_get_select_ids(_, _, SelectIds) ->
    SelectIds.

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

%%过滤不符合条件的剧情阵容英雄
filter_sys_formation_pos_info([], _, _, NewSysPosInfo) ->
    NewSysPosInfo;
filter_sys_formation_pos_info([{Pos, Id, IsFlag} | Rest], PartnerHpRadio, PartnerList, NewSysPosInfo) ->
    {LimitLev, LimitStar, LimitBreak} = ?filter_condition,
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

%%得到全部首通奖励
get_all_reward_list(_DunIds, _RewardDunIds, [], RewardList) ->
    RewardList;
get_all_reward_list(DunIds, RewardDunIds, [Id | Rest], RewardList) ->
    case lists:member(Id, DunIds) of
        true ->
            case lists:member(Id, RewardDunIds) of
                true ->
                    get_all_reward_list(DunIds, RewardDunIds, Rest, RewardList);
                _ ->
                    case secret_dun_data:get_first_reward(Id) of
                        RewardListData when is_list(RewardListData) ->
                            get_all_reward_list(DunIds, RewardDunIds, Rest, RewardList ++ RewardListData);
                        _ ->
                            get_all_reward_list(DunIds, RewardDunIds, Rest, RewardList)
                    end
            end;
        _ ->
            get_all_reward_list(DunIds, RewardDunIds, Rest, RewardList)
    end;
get_all_reward_list(_DunIds, _RewardDunIds, _, RewardList) ->
    RewardList.