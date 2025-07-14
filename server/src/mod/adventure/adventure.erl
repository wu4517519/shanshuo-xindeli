%%----------------------------------------------------
%% 冒险
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(adventure).
-export([
    init/0
    ,login/1
    ,logout/1
    ,zero_flush/1
    ,gm/2
    ,push_base/1
    ,push_buff/1
    ,push_skill/1
    ,push_room/1
    ,push_shop/1
    ,push_bag/1
    ,push_partners/1
    ,push_unit_room/1
    ,push_round_reward/1
    ,get_round_reward/2
    ,set_use_partner/2
    ,set_partners/2
    ,enter_map/2
    ,evt_drop/2
    ,item_concat_to_cli/2
    ,goto_floor/4
    ,enter_room/2
    ,acc_room_num/3
    ,log_save_task/3
    ,room_finish/2
    ,reset_room_status/2
    ,use_skill/3
    ,buy/2
    ,is_open_holiday/1
    ,gm_reset_floor/1
    ,buy_drug/2
]).
-include("common.hrl").
-include("role.hrl").
-include("role_misc.hrl").
-include("adventure.hrl").
-include("gain.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("pos.hrl").
-include("map.hrl").
-include("unit.hrl").
-include("vip.hrl").
-include("assets.hrl").
-include("game_assets.hrl").
-include("looks.hrl").
-include("timer.hrl").
-include("partner.hrl").
-include("formation.hrl").
-include("var.hrl").
-include("trigger.hrl").
-include("buff.hrl").
-include("holiday.hrl").
-include("cluster_dynamic_group.hrl").

%% BUG  重新修正不能重置的号的问题
gm_reset_floor(Role = #role{m_adventure = MAdventure}) ->
    zero_flush(Role#role{m_adventure = MAdventure#m_adventure{end_time = 0}}).

%% @doc 数据初始化
-spec init() -> #m_adventure{}.
init() -> #m_adventure{mine_combat_num = adventure_mine_data:get_const(free_attack)}.

%% @doc 角色登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_adventure = #m_adventure{id = Id, boss_room = 13, room_list = [_]}}) when Id > 0 andalso Id rem 10 =:= 0  ->
    NRole = match(Role, Id),
    {ok, adventure_mine:mail_round_reward( NRole)};
login(Role = #role{id = RoleId, m_adventure = #m_adventure{id = PassId}}) ->
    %% ets:insert(adventure_mine_floor_max, {RoleId, PassId}),
    %% adventure_mine_mgr:sync_role(Role),
    {ok, adventure_mine:mail_round_reward(Role)}.

%% @doc 角色下线处理
-spec logout(#role{}) -> {ok, #role{}}.
logout(Role) ->
    {ok, Role}.

%% @doc 5点更新处理
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{end_time = EndTime, init_id = InitId, pass_id = PassId, id = Id, round_reward = RoundReward, kill_mon = KillMon}}) ->
    Now = date:unixtime(),
    case Now >= EndTime of 
        true ->
%%            NewId = max(1, Id - adventure_data:get_const(reverse_layer)),
            NewId = case lists:member(PassId, adventure_mine_data:floor_list()) of
                        %% true -> min(Id, max(1, PassId - 1 - adventure_data:get_const(reverse_layer)));
                        _ -> min(Id, max(1, PassId - adventure_data:get_const(reverse_layer)))
                    end,
            LasteNum = util:if_true(InitId > 0, max(0, Id - InitId), 999),
            NewBuffList = case InitId > 0 of
                              true  ->
                                  adventure_data:get_init_buffs(LasteNum);
                              _ -> []
                          end,
            RestRoundRewardId = [RewardId ||{RewardId, Count} <- adventure_data:list_round_reward(), KillMon >= Count, not lists:member(RewardId, RoundReward)],
            RestRoundReward = lists:flatten([maps:get(items, adventure_data:round_reward(RewardId), []) || RewardId <- RestRoundRewardId]),
            {Assets, Items} = format:split_assets_items(RestRoundReward),
            Role1 = Role#role{m_adventure = MAdventure#m_adventure{id = NewId, laste_num = LasteNum, init_id = NewId, current_id = NewId, room_list = [], start_time = 0, end_time = 0, plist = [], shop_list = [], buff_list = NewBuffList, bag_list = [], skill_used = [], round_evt_group = [], round_reward = [], kill_mon = 0, mine_combat_num = adventure_mine_data:get_const(free_attack), mine_round_combat = 0, mine_round_reward = [], mine_buy_count = 0}},
            {ok, NRole} = case RestRoundReward of
                              [_ | _] ->
                                  mail:add(Role1, {?T("冒险目标奖励发放"), ?T("亲爱的冒险者大人，您在上一轮中有击杀守卫的目标奖励未领取，特通过邮件发放，请查收！"), Assets, Items, ?T("冒险奖励补发"), ?day_s + date:unixtime()});
                              _ ->
                                  {ok, Role1}
                          end,
            push_base(NRole),
            push_partners(NRole),
            sys_conn:pack_send(20612, {}),
            push_buff(NRole),
            %% adventure_mine:push_round_reward(NRole),
            %% ets:insert(adventure_mine_floor_max, {RoleId, NewId}),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% @doc GM处理
-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role, {reset}) ->
    %% adventure_mgr:info(season),
    cluster_dynamic_group:group_cast(?cluster_group_type_normal, adventure_mgr, info, [season]),
    role_group:apply(world, {?MODULE, gm, [{reset_mine}]}),
    {ok, Role};
gm(Role = #role{m_adventure = MAdventure}, {reset_mine}) ->
    zero_flush(Role#role{m_adventure = MAdventure#m_adventure{end_time = 0}});
gm(Role = #role{m_adventure = MAdventure = #m_adventure{room = RoomId, room_list = RoomList}}, {set_evt, EvtId}) ->
    #{} = adventure_data:get_evt(EvtId),
    Room = lists:keyfind(RoomId, #a_room.id, RoomList),
    NewRoom = Room#a_room{evt_id = EvtId, status = ?adventure_status_doing, ext = []},
    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
    NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
    push_room(NewRoom),
    {ok, NRole};
gm(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList, id = Id, pass_id = PassId}}, {pass_all}) ->
    NewRoomList = [I#a_room{status = ?adventure_status_finish} || I <- RoomList],
    NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, pass_num = length(NewRoomList), explore_num = length(NewRoomList), pass_id = max(Id, PassId)}},
    push_base(NRole),
    push_room(NRole),
    {ok, NRole};
gm(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{ pass_id = PassId}}, {set_floor, N}) ->
    Role1 = Role#role{m_adventure = MAdventure#m_adventure{room_list = [], pass_id = max(N-1, PassId)}},
    NRole = match(Role1, N),
    push_base(NRole),
    push_room(NRole),
    %% ets:insert(adventure_mine_floor_max, {RoleId, N}),
    {ok, NRole};
gm(#role{id = RoleId}, {clear_time, Floor}) ->
    Pid = adventure_mine_lib:cluster_get_zone_pid(RoleId),
    %% adventure_mine_zone:info(Pid, {gm_clear_time, Floor}),
    ok.

%% @doc 推送基本信息
-spec push_base(#role{}) -> ok.
push_base(_Role = #role{m_adventure = #m_adventure{pass_id = PassId, explore_num = ExploreNum, id = Id, room = Room, start_time = StartTime, end_time = EndTime, is_kill_boss = IsKillBoss, map_id = MapId, room_list = RoomList, current_id = CurrentId}}) ->
    IsAllFinish = util:if_true([1 || #a_room{status = Status, evt_id = EvtId} <- RoomList, Status =/= ?adventure_status_finish, not lists:member(evt_type(EvtId), [box,shop])] =:= [], 1, 0),
    sys_conn:pack_send(20600, {PassId, ExploreNum, Id, Room, IsKillBoss, MapId, IsAllFinish, StartTime, EndTime, CurrentId}),
    ok.

%% @doc 推送BUFF信息
-spec push_buff(#role{}) -> ok.
push_buff(Role = #role{m_adventure = #m_adventure{buff_list = BuffList}}) ->
    HolidayBuffList = util:if_true(is_open_holiday(Role) =:= 1, [{?adventure_holiday_buff, 1}], []),
    sys_conn:pack_send(20601, {BuffList, HolidayBuffList}),
    ok.

%% @doc 推送技能信息
-spec push_skill(#role{}) -> ok.
push_skill(#role{m_adventure = #m_adventure{skill_list = SkillList, skill_used = SkillUsed}}) ->
    CliSkillList = [{Id, Num, list_util:keyfind(Id, SkillUsed, 0)} || {Id, Num} <- SkillList],
    sys_conn:pack_send(20609, {CliSkillList}),
    ok.

%% @doc 推送伙伴存活信息
-spec push_partners(#role{}) -> ok.
push_partners(#role{m_adventure = #m_adventure{partner_id = PId, plist = PList}}) ->
    CombatRound = util:get(adventure_combat_round, 1),
    put(adventure_combat_round, 0),
    PushList = [{{Hp, partner:to_partner_info_p(P)}}|| P = #partner{all_attr = #attr{hp = Hp}} <-PList],
    sys_conn:pack_send(20604, {PId, CombatRound, PushList}),
    ok.

%% @doc 推送背包信息
-spec push_bag(#role{}) -> ok.
push_bag(Role = #role{m_adventure = #m_adventure{bag_list = BagItems}}) ->
    VipRio = case vip:get_effect(Role, normal) of
                L = [_|_] ->
                    list_util:keyfind(adventure, L, 0);
                 _ -> 0
             end,
    sys_conn:pack_send(20606, {BagItems, VipRio}),
    ok.

%% @doc 神秘商店
push_shop(#role{m_adventure = #m_adventure{shop_list = ShopList}}) ->
    sys_conn:pack_send(20632, {ShopList}),
    ok.

%% @doc 推送房间信息
-spec push_room(#role{} | #a_room{}) -> ok.
push_room(#role{m_adventure = #m_adventure{room_list = RoomList}}) ->
    CliL = [room_to_cli(I) || I <- RoomList],
    sys_conn:pack_send(20602, {CliL}),
    ok;
push_room(Room = #a_room{}) ->
    push_room([Room]);
push_room(RoomL) ->
    sys_conn:pack_send(20603, {[room_to_cli(I) || I <- RoomL]}),
    ok.

%% @doc 存活动单位列表
-spec push_unit_room(#role{}) -> ok.
push_unit_room(#role{m_adventure = #m_adventure{room_list = RoomList}}) ->
    Data = 
    case [{RoomId, EvtId} || #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing} <- RoomList, lists:member(evt_type(EvtId), [mon, mon2, mon3, mon4])] of 
        [] ->
            [{RoomId, EvtId} || #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing} <- RoomList, lists:member(evt_type(EvtId), [boss])];
        L -> 
            L 
    end,
    sys_conn:pack_send(20611, {Data}),
    ok.

%% @doc 房间数据转换成客户端需求
room_to_cli(#a_room{id = Id, status = Status, lock = Lock, evt_id = EvtId = 0, res_id = ResId}) ->
    NewStatus = case Status of 
        ?adventure_status_doing -> ?adventure_status_doing;
        ?adventure_status_finish -> ?adventure_status_finish;
        _ when Lock =:= ?true -> ?adventure_status_idle;
        _ -> ?adventure_status_cando 
    end,
    {Id, NewStatus, 0, EvtId, ResId};
room_to_cli(#a_room{id = Id, status = Status, lock = Lock, evt_id = EvtId, res_id = ResId}) ->
    NewEvtId = case adventure_data:get_evt(EvtId) of 
        #{evt_type := boss} when Status =:= ?adventure_status_finish ->
            adventure_data:get_const(next_floor_evt_id);
        #{def_show := 1} -> EvtId;
        %% _ when Status =:= ?adventure_status_idle -> 0;
        _ -> EvtId 
    end,
    NewStatus = case Status of 
        ?adventure_status_doing -> ?adventure_status_doing;
        ?adventure_status_finish -> ?adventure_status_finish;
        _ when Lock =:= ?true -> ?adventure_status_idle;
        _ -> ?adventure_status_cando 
    end,
    %% ?DEBUG("===id:~w status:~w evt_id:~w", [Id, Status, NewEvtId]),
    {Id, NewStatus, 0, NewEvtId, ResId}.

%% @doc 推送每轮额外奖励
-spec push_round_reward(#role{}) -> ok.
push_round_reward(#role{m_adventure = #m_adventure{round_reward = RoundReward, kill_mon = KillMon}}) ->
    Fun = fun({Id, Count}, Acc)->
            case lists:member(Id, RoundReward) of
                true -> [{Id, 2} | Acc];
                _ -> [{Id, util:if_true(KillMon >= Count, ?true, ?false)} | Acc]
            end
        end,
    Data = lists:foldl(Fun, [], adventure_data:list_round_reward()),
    sys_conn:pack_send(20634, {Data, KillMon}),
    ok.

%% @doc 领取每轮额外奖励
-spec get_round_reward(#role{}, Id::pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_round_reward(Role = #role{m_adventure = MAdventure = #m_adventure{kill_mon = KillMon, round_reward = RoundReward}}, 0) ->
    RestRoundRewardId = [RewardId ||{RewardId, Count} <- adventure_data:list_round_reward(), KillMon >= Count, not lists:member(RewardId, RoundReward)],
    RestRoundReward = lists:flatten([maps:get(items, adventure_data:round_reward(RewardId), []) || RewardId <- RestRoundRewardId]),
    case RestRoundReward of
        [_ | _] ->
            GL = format:val_to_gain(RestRoundReward, adventure),
            case role_gain:do_notice(Role, GL) of
                {ok, Role1} ->
                    NRole = Role1#role{m_adventure = MAdventure#m_adventure{round_reward = RestRoundRewardId ++ RoundReward}},
                    log:log_gain(GL, Role, NRole, ?log_adventure, util:fbin("一键领取冒险每轮奖励:~w", [RestRoundRewardId])),
                    push_round_reward(NRole),
                    {ok, NRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("没有可领取的奖励")}
    end;
get_round_reward(Role = #role{m_adventure = MAdventure = #m_adventure{kill_mon = KillMon, round_reward = RoundReward}}, Id) ->
    case adventure_data:round_reward(Id) of
        #{count := Count} when Count > KillMon ->
            {false, util:fbin("再击杀~w个守卫后即可领取", [Count - KillMon])};
        #{items := Items} ->
            case lists:member(Id, RoundReward) of
                true ->
                    {false, ?T("奖励已领取")};
                false ->
                    GL = format:val_to_gain(Items, adventure),
                    case role_gain:do_notice(Role, GL) of
                        {ok, Role1} ->
                            NRole = Role1#role{m_adventure = MAdventure#m_adventure{round_reward = [Id | RoundReward]}},
                            log:log_gain(GL, Role, NRole, ?log_adventure, util:fbin("冒险每轮奖励id:~w", [Id])),
                            push_round_reward(NRole),
                            {ok, NRole};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end
            end;
        _ ->
            {false, ?T("奖励不存在")}
    end.

%% @doc 领取每轮额外奖励
-spec buy_drug(#role{}, Num::pos_integer()) -> {ok, #role{}} | {false, binary()}.
buy_drug(Role = #role{m_adventure = MAdventure = #m_adventure{skill_list = SkillList}}, Num) ->
    Expend = [{ItemId, ItemNum * Num} || {ItemId, ItemNum} <- adventure_data:get_const(poison_price)],
    GL = format:val_to_loss(Expend, adventure),
    case role_gain:do(Role, GL) of
        {ok, Role1} ->
            SkillId = 2,
            OldNum = list_util:keyfind(SkillId, SkillList, 0),
            NewSkillList = lists:keystore(SkillId, 1, SkillList, {SkillId, OldNum + Num}),
            NRole = Role1#role{m_adventure = MAdventure#m_adventure{skill_list = NewSkillList}},
            log:log_gain(GL, Role, NRole, ?LS("冒险购买药剂"), util:fbin("冒险购买药剂,当前药剂:~w,购买药剂:~w", [OldNum, Num])),
            Msg1 = color:format({string, {store_enunciation, ?T("获得")}}),
            Msg2 = color:format({string, {purple, ?T("驱魂药剂")}}),
            Msg3 = color:format({string, {green, util:fbin(?T("x~w"), [Num])}}),
            Msg = <<Msg1/binary, Msg2/binary, Msg3/binary>>,
            sys_conn:pack_send(12743, {Msg}),
            push_skill(NRole),
            {ok, NRole};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {false, #loss{msg = Msg}} ->
            {false, Msg}
    end.

%% @doc 进入地图
-spec enter_map(#role{}, normal | tuple()) -> {ok, #role{}}.
enter_map(Role = #role{m_adventure = #m_adventure{plist = _PList}}, _Pos) ->
    {ok, Role}.

%% @doc 初始化冒险信息
-spec init_adventure(#role{}) -> #role{}.
init_adventure(Role = #role{lev = Lev, m_adventure = #m_adventure{room_list = [], id = Id}}) ->
    case Lev >= adventure_data:get_const(open_lev) of 
        true -> 
            NRole = match(Role, max(1, Id)),
            push_base(NRole),
            push_room(NRole),
            log:save(join, {NRole, ?LS("神界探险"), ?LS("进入层")}),
            NRole;
        _ -> Role 
    end;
init_adventure(Role) ->
    Role.

%% @doc 匹配刷新层数据
match(Role = #role{m_adventure = MAdventure}, Id) ->
    case lists:member(Id, adventure_mine_data:floor_list()) of
        %% true ->
        %%     NRole = Role#role{m_adventure = MAdventure#m_adventure{id = Id, boss_room = 13, room_list = [#a_room{id = 13, status = ?adventure_status_finish}], explore_num = 0, is_kill_boss = ?true, init_time = date:unixtime(), current_id = Id}},
        %%     NRole;
        _ ->
            Data = adventure_data:get_floor(Id),
            MapId = util:rand_list(maps:get(map_list, Data)),
            RoomList = [#a_room{id = RoomId, res_id = util:rand_list(adventure_data:get_tile({MapId, RoomId}))} || RoomId <- lists:seq(1, maps:get(room_num, Data))],
            Role1 = Role#role{m_adventure = MAdventure#m_adventure{id = Id, boss_room = 0, room_list = RoomList, explore_num = 0, is_kill_boss = ?false, init_time = date:unixtime(), map_id = MapId, current_id = Id}},
            init_first_room(maps:get(init_evts, Data), Role1, Data)
    end.
init_first_room([], Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList}}, Data) ->
    {InitEvtNum, _} = util:rand_list(maps:get(init_evt_num, Data, [{0, 1}]), 2),
    NewRoomList = init_room_evt(InitEvtNum, RoomList, maps:get(init_evt_list, Data, [])),
    Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}};
init_first_room([{RoomId, EvtId, Status} | T], Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList}}, Data) ->
    Lock = util:if_true(Status >= ?adventure_status_doing, ?false, ?true),
    case adventure_data:get_evt(EvtId) of 
        #{evt_type := boss} ->
            Room = lists:keyfind(RoomId, #a_room.id, RoomList),
            NewRoom = Room#a_room{evt_id = EvtId, init_evt_id = EvtId, status = Status, lock = Lock},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            Role1 = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, boss_room = RoomId}},
            {NRole, _} = do_reset_room_status([-1,1,5,-5,4,-4,6,-6], Role1, NewRoom, []),
            init_first_room(T, NRole, Data);
        _ ->
            Room = lists:keyfind(RoomId, #a_room.id, RoomList),
            NewRoom = Room#a_room{evt_id = EvtId, init_evt_id = EvtId, status = Status, lock = Lock},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            Role1 = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, first_room = RoomId, room = RoomId}},
            {NRole, _} = do_reset_room_status([-1,1,5,-5,4,-4,6,-6], Role1, NewRoom, []),
            init_first_room(T, NRole, Data) 
    end.
init_room_evt(0, RoomList, _EvtList) ->
    RoomList;
init_room_evt(_, RoomList, []) ->
    RoomList;
init_room_evt(N, RoomList, EvtList) ->
    {EvtId, _} = util:rand_list(EvtList, 2),
    case [R || R = #a_room{status = ?adventure_status_idle, init_evt_id = 0} <- RoomList] of 
        [] -> RoomList;
        RL ->
            Room = #a_room{id = RoomId} = util:rand_list(RL),
            NewRoom = Room#a_room{evt_id = EvtId, init_evt_id = EvtId},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            init_room_evt(N - 1, NewRoomList, EvtList)
    end.

%% @doc 房间通关
-spec room_finish(#role{}, #a_room{}) -> #role{}.
room_finish(Role, Room = #a_room{evt_id = EvtId}) ->
    Role1 = reset_room_status(Role, Room),
    NRole = auto_open_room(Role1),
    do_finish_evt(adventure_data:get_evt(EvtId), Room, NRole).
do_finish_evt(#{evt_id := Evt, finish_act := [{new_evt, EvtsList0}]}, R, Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList}}) ->
    %% L = [R || R = #a_room{status = ?adventure_status_finish, evt_id = EvtId} <- RoomList, not lists:member(evt_type(EvtId), [boss, block, init])],
    EvtsList = [{EvtId, Rand} || {EvtId, Rand} <- EvtsList0, evt_type(EvtId) =/= rand_evt, maps:get(conds, adventure_data:get_evt(EvtId), []) =:= [], not lists:keymember(new_evt, 1, maps:get(finish_act, adventure_data:get_evt(EvtId), []))], %% 踢除非法事件，防止死循环出现
    case EvtsList =/= [] of
        true ->
            %% R = util:rand_list(L),
            {EvtId, _} = util:rand_list(EvtsList, 2),
            NewRoom = R#a_room{evt_id = EvtId, status = ?adventure_status_doing},
            NewRoomList = lists:keyreplace(R#a_room.id, #a_room.id, RoomList, NewRoom),
            push_room([NewRoom]),
            notice:alert(?T("一个宝箱掉了出来")),
            ?DEBUG("~ts=触发新事件 new_evt=~w", [Role#role.name, EvtId]),
            Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}};
        _ ->
            ?ERR("~ts通关事件处理出错：evt=~w evts=~w", [Role#role.name, Evt, EvtsList]),
            Role 
    end;
do_finish_evt(_Evt, _Room, Role) ->
    %% ?DEBUG("finish_evt=~w", [_Evt]),
    Role.

%% 自动翻牌处理
auto_open_room(Role = #role{m_adventure = #m_adventure{id = Id, room_list = RoomList}}) ->
    case adventure_data:get_floor(Id) of 
        #{auto_open := 1} -> 
            do_auto_open_room(RoomList, Role);
        _ ->
            Role 
    end.
do_auto_open_room([], Role) ->
    Role;
do_auto_open_room([#a_room{id = RoomId, lock = ?false, status = Status} | T], Role) 
  when Status =:= ?adventure_status_idle
  orelse Status =:= ?adventure_status_cando
  ->
    case enter_room(Role, RoomId) of 
        {ok, NRole} ->
            do_auto_open_room(T, NRole);
        _ ->
            do_auto_open_room(T, Role)
    end;
do_auto_open_room([_ | T], Role) ->
    do_auto_open_room(T, Role).

%% @doc 获取事件标志
-spec evt_type(pos_integer()) -> atom().
evt_type(0) -> null;
evt_type(EvtId) ->
    maps:get(evt_type, adventure_data:get_evt(EvtId)).

%% @doc 获取事件组
evt_group(0) -> null;
evt_group(EvtId) ->
    maps:get(evt_group, adventure_data:get_evt(EvtId)).

%% @doc 重新计算周围房间状态
-spec reset_room_status(#role{}, #a_room{}) -> #role{}.
reset_room_status(Role = #role{m_adventure = #m_adventure{id = _Id}}, Room) ->
    {NRole, UpdateL} = do_reset_room_status([-1,1,5,-5,4,-4,6,-6], Role, Room, []),
    push_room([Room | UpdateL]),
    NRole.
do_reset_room_status([], Role, _Room, L) ->
    continue_open_room(L, Role, L);
do_reset_room_status([N | T], Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = Status}, L) ->
    #{lock := NeedLock, evt_type := EvtType} = adventure_data:get_evt(EvtId),
    NextRoomId = next_id(RoomId, N),
    case lists:keyfind(NextRoomId, #a_room.id, RoomList) of 
        #a_room{status = ?adventure_status_doing} ->
            do_reset_room_status(T, Role, Room, L);
        #a_room{status = ?adventure_status_finish} ->
            do_reset_room_status(T, Role, Room, L);
        _ when EvtType =:= block ->
            do_reset_room_status(T, Role, Room, L);
        R = #a_room{lock = ?false, status = NextStatus} when NeedLock =:= ?true andalso Status =:= ?adventure_status_doing ->
            NewR = R#a_room{lock = ?true, status = util:if_true(N rem 2 =/= 0, ?adventure_status_cando, NextStatus)},
            NewRoomList = lists:keyreplace(NextRoomId, #a_room.id, RoomList, NewR),
            NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
            do_reset_room_status(T, NRole, Room, [NewR | L]);
        R = #a_room{lock = ?true, status = NextStatus} when NeedLock =:= ?true andalso Status =:= ?adventure_status_finish ->
            L1 = [lists:keyfind(next_id(NextRoomId, I), #a_room.id, RoomList) || I <- [-1,1,5,-5,4,-4,6,-6]],
            case [1 || #a_room{status = ?adventure_status_doing, evt_id = EvtId1} <- L1, maps:get(lock, adventure_data:get_evt(EvtId1), 0) =:= ?true] of 
                [] -> %% 可解锁
                    NewR = R#a_room{lock = ?false, status = util:if_true(N rem 2 =/= 0, ?adventure_status_cando, NextStatus)},
                    NewRoomList = lists:keyreplace(NextRoomId, #a_room.id, RoomList, NewR),
                    NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
                    do_reset_room_status(T, NRole, Room, [NewR | L]);
                _ when NextStatus =:= ?adventure_status_idle andalso N rem 2 =/= 0 ->
                    NewR = R#a_room{status = ?adventure_status_cando},
                    NewRoomList = lists:keyreplace(NextRoomId, #a_room.id, RoomList, NewR),
                    NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
                    do_reset_room_status(T, NRole, Room, [NewR | L]);
                _ ->
                    do_reset_room_status(T, Role, Room, L) 
            end;
        R = #a_room{status = ?adventure_status_idle} when (Status =:= ?adventure_status_finish orelse Status =:= ?adventure_status_doing) andalso N rem 2 =/= 0 ->
            NewR = R#a_room{status = ?adventure_status_cando},
            NewRoomList = lists:keyreplace(NextRoomId, #a_room.id, RoomList, NewR),
            NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
            do_reset_room_status(T, NRole, Room, [NewR | L]);
        _ ->
            do_reset_room_status(T, Role, Room, L) 
    end.

%% 特殊事件需要继续开启相隔的房间，防止锁死
continue_open_room([], Role, L) ->
    {Role, L};
continue_open_room([Room = #a_room{status = ?adventure_status_cando, evt_id = EvtId} | T], Role, L) when EvtId > 0 ->
    case adventure_data:get_evt(EvtId) of 
        #{conds := [_ | _]} -> %% 带事件要求的
            {NRole, NewL} = do_continue_open_room([-1,1,5,-5], Role, Room, L, []),
            continue_open_room(T, NRole, NewL);
        _ ->
            continue_open_room(T, Role, L) 
    end;
continue_open_room([_ | T], Role, L) ->
    continue_open_room(T, Role, L).
do_continue_open_room([], Role, _Room, L, L2) ->
    continue_open_room(L2, Role, L);
do_continue_open_room([N | T], Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList}}, Room = #a_room{id = RoomId}, L, L2) -> 
    NextRoomId = next_id(RoomId, N),
    case lists:keyfind(NextRoomId, #a_room.id, RoomList) of 
        R = #a_room{status = ?adventure_status_idle} ->  
            NewR = R#a_room{status = ?adventure_status_cando},
            NewRoomList = lists:keyreplace(NextRoomId, #a_room.id, RoomList, NewR),
            NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
            NewL = lists:keystore(NextRoomId, #a_room.id, L, NewR),
            do_continue_open_room(T, NRole, Room, NewL, [NewR | L2]);
        _ ->
            do_continue_open_room(T, Role, Room, L, L2)
    end.

%% 下一房号(-1:左 1:右 -5:下 5:上 -4:右下 4:左上 6:右上 -6 左下
next_id(RoomId, -1) when RoomId rem 5 =:= 1 -> 0; 
next_id(RoomId, 1) when RoomId rem 5 =:= 0 -> 0;
next_id(RoomId, -6) when RoomId rem 5 =:= 1 -> 0;
next_id(RoomId, 4) when RoomId rem 5 =:= 1 -> 0;
next_id(RoomId, -4) when RoomId rem 5 =:= 0 -> 0;
next_id(RoomId, 6) when RoomId rem 5 =:= 0 -> 0;
next_id(RoomId, Add) ->
    RoomId + Add.

%% @doc 事件掉落产出
-spec evt_drop(#role{}, #{}) -> {list(), list()}.
evt_drop(Role, EvtData) ->
    BaseItems = maps:get(base_items, EvtData, []),
    DropIds = maps:get(drop_ids, EvtData, []),
    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
    Items = item_lib:merge(item_lib:to_cli_items2(DropItems), BaseItems),
    case NoticeMsg =/= <<>> of
        true -> put(adventure_notice_msg, [NoticeMsg | util:get(adventure_notice_msg, [])]);
        _ -> skip 
    end,
    {Items, []}.

%% @doc 来源合并处理
-spec item_concat_to_cli(list(), list()) -> list().
item_concat_to_cli(Items, BagItems) ->
    NewItems = [{Bid, Val, 2} || {Bid, Val} <- Items],
    NewBagItems = [{Bid, Val, 2} || {Bid, Val} <- BagItems],
    NewItems ++ NewBagItems.

%% @doc 进入指定层
-spec goto_floor(#role{}, pos_integer(), pos_integer(), atom()) -> {ok, #role{}} | {false, binary()}.
goto_floor(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{id = Id, buff_list = BuffList, laste_num = LasteNum, explore_num = ExploreNum, pass_id = PassId}, lev = Lev, power = Power}, NextId, Cost, Label) ->
    case adventure_data:get_floor(NextId) of 
        #{lev := LimitLev} when LimitLev > Lev andalso NextId > PassId andalso NextId > Id ->
            {false, util:fbin(?T("需要等级[~w]开启下一层"), [LimitLev])};
        #{power := LimitPower} when LimitPower > Power andalso NextId > PassId andalso NextId > Id ->
            {false, util:fbin(?T("需要战力[~w]开启下一层"), [LimitPower])};
        #{} ->
            AllGL = case Cost > 0 of 
                         true -> format:val_to_loss([{?assets_coin, Cost}], adventure);
                         _ -> []
                     end,
            case role_gain:do_notice(Role, AllGL) of 
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{reason = eqm_bag_full, msg = Msg}} ->
                    notice:open_bag_full(Role),
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NewBuffList = case NextId >= PassId of
                                      true -> BuffList -- adventure_data:get_init_buffs(LasteNum);
                                      _ -> BuffList
                                  end,
                    Role2 = Role1#role{m_adventure = MAdventure#m_adventure{id = NextId, buff_list = NewBuffList, pass_id = max(NextId, PassId), pass_num = 0, explore_num = 0, room = 0, room_list = [], current_id = NextId}},
                    Role3 = match(Role2, NextId),
                    NRole = role_trigger:fire([#evt_adventure_goto_floor{id = NextId}, #evt_adventure_floor_count{}], Role3),
                    %% ets:insert(adventure_mine_floor_max, {RoleId, NextId}),
                    push_base(NRole),
                    push_room(NRole),
                    push_buff(NRole),
                    push_skill(NRole),
                    push_bag(Role),
                    %% case lists:member(NextId - 1, adventure_mine_data:floor_list()) of
                    %%     false ->
                    %%         push_bag(Role);  %% 屏蔽收益弹窗
                    %%     _ ->
                    %%         skip
                    %% end,
                    log:log_gain(AllGL, Role, NRole, ?log_adventure, util:fbin("重置层:~w=>~w,explore_num:~w,~w", [Id, NextId, ExploreNum, Label])),
                    log:save(join, {NRole, ?LS("神界探险"), ?LS("进入层")}),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("层数据不存在")}
    end.

%% @doc 进入指定房间
-spec enter_room(#role{}, RoomId::pos_integer()) -> {ok, #role{}} | {false, binary()}.
enter_room(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList, id = Id, explore_num = ExploreNum, pass_num = PassNum, boss_room = BossNum, round_evt_group = RoundEvtGroup}}, RoomId) ->
    case combat_lib:in_type_combat(Role, ?COMBAT_TYPE_ADVENTURE) of 
        true ->
            {false, ?T("正在战斗")};
        false ->
            case lists:keyfind(RoomId, #a_room.id, RoomList) of 
                %% #a_room{status = ?adventure_status_finish} ->
                %%     {false, ?T("未探索岛屿不能进入")};
                #a_room{lock = ?true} ->
                    {false, ?T("击败附近守卫后可探索该区域")};
                Room = #a_room{status = Status} when Status =:= ?adventure_status_idle orelse Status =:= ?adventure_status_cando ->
                    case check_room_cond(Role, Room) of 
                        {false, Reason} ->
                            {false, Reason};
                        true ->
                            EvtId0 = 
                            case Room of
                                #a_room{evt_id = 0} -> make_evt(Role, Room);
                                _ -> Room#a_room.evt_id 
                            end, 
                            EvtId = case adventure_data:get_evt(EvtId0) of 
                                        #{evt_type := rand_evt, effect := Effect} -> element(1, util:rand_list(Effect, 2));
                                        _ -> EvtId0 
                                    end,
                            #{evt_type := EvtType, evt_group := EvtGroup} = adventure_data:get_evt(EvtId),
                            {NewStatus, NewPassNum, NewBossRoom} = 
                            case EvtType of
                                null -> {?adventure_status_finish, PassNum + 1, BossNum};
                                block -> {?adventure_status_finish, PassNum + 1, BossNum};
                                boss -> {?adventure_status_doing, PassNum, RoomId};
                                _ -> {?adventure_status_doing, PassNum, BossNum}
                            end,
                            {_, EvtGroupCount} = list_util:keyfind(EvtGroup, 1, RoundEvtGroup, {EvtGroup, 0}),
                            NewRoundEvtGroup = lists:keystore(EvtGroup, 1, RoundEvtGroup, {EvtGroup, EvtGroupCount + 1}),
                            NewRoom = Room#a_room{status = NewStatus, evt_id = EvtId, idx = ExploreNum + 1, init_evt_id = EvtId0},
                            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
                            Role2 = Role#role{m_adventure = MAdventure#m_adventure{room = RoomId, room_list = NewRoomList, explore_num = ExploreNum + 1, pass_num = NewPassNum, boss_room = NewBossRoom, round_evt_group = NewRoundEvtGroup}},
                            Role3 = acc_room_num(Role2, Id, 1),
                            Role4 = role_trigger:fire([#evt_adventure_explore{num = 1}, #evt_enter_adventure{evt_id = EvtId}], Role3),
                            NRole = reset_room_status(Role4, NewRoom),
                            log:save(join, {NRole, ?LS("神界探险"), ?LS("探索")}),
                            log_save_task(NRole, EvtType, 0),
                            rank_listener:handle(adventure, NRole, 1),
%%                            rank_listener:handle(adventure_holiday, NRole, 1),
                            {ok, NRole} 
                    end;
                #a_room{status = _Status, lock = _Lock} ->
                    ?DEBUG("角色[~ts]操作房间:~w==status=~w lock =~w", [Role#role.name, RoomId, _Status, _Lock]),
                    {false, <<>>};
                _ ->
                    {false, ?T("岛屿不存在")}
            end 
    end.

%% 房间条件
check_room_cond(_Role, #a_room{evt_id = 0}) ->
    true;
check_room_cond(Role, #a_room{evt_id = EvtId}) ->
    do_check_room_cond(Role, maps:get(conds, adventure_data:get_evt(EvtId), [])).
do_check_room_cond(_Role, []) ->
    true;
do_check_room_cond(Role, [I | T]) ->
    case do_check_room_cond(Role, I) of 
        {false, Reason} ->
            {false, Reason};
        true ->
            do_check_room_cond(Role, T) 
    end;
do_check_room_cond(#role{m_adventure = #m_adventure{room_list = RoomList}}, {explore_all}) ->
    case [1 || #a_room{status = Status, evt_id = EvtId} <- RoomList, Status < ?adventure_status_doing, (EvtId =:= 0 orelse maps:get(conds, adventure_data:get_evt(EvtId), []) =:= [])] of 
        [] -> true;
        _ -> {false, ?T("完成本层所有探索后解锁")}
    end;
do_check_room_cond(#role{m_adventure = #m_adventure{room_list = RoomList}}, {kill_mon_all}) ->
    case [1 || #a_room{status = Status, evt_id = EvtId} <- RoomList, Status < ?adventure_status_finish, (EvtId =:= 0 orelse (maps:get(conds, adventure_data:get_evt(EvtId), []) =:= [] andalso evt_type(EvtId) =:= mon))] of 
        [] -> true;
        _ -> {false, ?T("消灭所有怪物后解锁")}
    end;
do_check_room_cond(_Role, _Cond) ->
    ?ERR("~ts 条件解析失败:~w", [_Role#role.name, _Cond]),
    {false, ?T("条件未达成")}.

%% @doc 产生一个事件
make_evt(Role = #role{m_adventure = #m_adventure{room_list = RoomList, id = Id, boss_room = BossRoom}}, Room) ->
    FloorData = #{evt_list := EvtList0} = adventure_data:get_floor(Id),
    PosEvts = maps:get(pos_evt_list, FloorData, []),
    case lists:keyfind(Room#a_room.id, 1, PosEvts) of 
        {_, EvtId} -> EvtId;
        _ ->
            case [R || R = #a_room{evt_id = 0} <- RoomList] of 
                %% [Room] when BossRoom =:= 0 -> %% 最后一个如果boss未出现 出boss处理
                %%     BossEvts = [{EvtId,Rand} || {EvtId, Rand} <- EvtList0, evt_type(EvtId) =:= boss], 
                %%     ?DEBUG("===~w  boss_evts:~w", [Id, BossEvts]),
                %%     element(1, util:rand_list(BossEvts, 2));
                _ ->
                    EvtList = calc_can_out(EvtList0, Role, Room, []),
                    case calc_must_out(EvtList, Role, []) of 
                        [] ->
                            element(1, util:rand_list(EvtList, 2));
                        Evts ->
                            element(1, util:rand_list(Evts, 2)) 
                    end 
            end 
    end.

%% 计算能出
calc_can_out([], _Role, _Room, L) ->
    L;
calc_can_out([{EvtId, Rand} | T], Role = #role{m_adventure = #m_adventure{room_list = RoomList, explore_num = ExploreNum, boss_room = BossRoom, round_evt_group = RoundEvtGroup}}, Room, L) ->
    case adventure_data:get_evt(EvtId) of 
        EvtData = #{evt_group := EvtGroup, max_num := MaxNum, round_max_num := RoundMaxNum, next_out_num := NextOutNum, evt_type := EvtType} ->
            Conds = maps:get(conds, EvtData, []),
            case ExploreNum >= maps:get(can_out_num, EvtData, 0) andalso Conds =:= [] of 
                true when BossRoom =:= 0 orelse EvtType =/= boss ->
                    case (MaxNum =:= 0 orelse EvtGroup =:= 0 orelse MaxNum > length([1 || R <- RoomList, evt_group(R#a_room.init_evt_id) =:= EvtGroup]))
                        andalso (RoundMaxNum =:= 0 orelse EvtGroup =:= 0 orelse RoundMaxNum > list_util:keyfind(EvtGroup, RoundEvtGroup, 0)) of
                        true ->
                            case NextOutNum =:= 0 orelse EvtGroup =:= 0 orelse lists:min([99 | [ExploreNum-Idx || #a_room{idx = Idx, init_evt_id = EvtId1} <- RoomList, evt_group(EvtId1) =:= EvtGroup]]) >= NextOutNum of
                                true when EvtType =:= block -> %% 障碍物 不能出在相邻对角线上 要不可能出现卡死无法继续情况
                                    L1 = [lists:keyfind(next_id(Room#a_room.id, I), #a_room.id, RoomList) || I <- [-4,4,6,-6]],
                                    case [1 || #a_room{status = ?adventure_status_doing, evt_id = EvtId1} <- L1, maps:get(evt_type, adventure_data:get_evt(EvtId1)) =:= EvtType] of 
                                        [] ->
                                            calc_can_out(T, Role, Room, [{EvtId, Rand} | L]);
                                        _ -> 
                                            calc_can_out(T, Role, Room, L) 
                                    end;
                                true ->
                                    calc_can_out(T, Role, Room, [{EvtId, Rand} | L]);
                                _ ->
                                    calc_can_out(T, Role, Room, L) 
                            end;
                        _ ->
                            calc_can_out(T, Role, Room, L) 
                    end;
                _ ->
                    calc_can_out(T, Role, Room, L) 
            end;
        _ ->
            calc_can_out(T, Role, Room, L) 
    end.

%% 计算必出
calc_must_out([], _Role, L) ->
    L;
calc_must_out([{EvtId, Rand} | T], Role = #role{m_adventure = #m_adventure{room_list = RoomList, explore_num = ExploreNum}}, L) ->
    #{must_out_num := MustOutNum} = adventure_data:get_evt(EvtId),
    case MustOutNum > 0 andalso ExploreNum >= MustOutNum andalso not lists:keymember(EvtId, #a_room.init_evt_id, RoomList) of 
        true ->
            calc_must_out(T, Role, [{EvtId, Rand} | L]);
        _ ->
            calc_must_out(T, Role, L) 
    end.

%% @doc 记录已通关房间数
-spec acc_room_num(#role{}, pos_integer(), pos_integer()) -> #role{}.
acc_room_num(Role, FloorId, Num) when is_integer(Num) andalso is_integer(FloorId)->
    Role;
%%    Count = var:get_var(Role, acc, ?var_adventure_room, 0),
%%    case Num > 0 of
%%        true ->
%%            Explore =
%%            case (days_rank:data_mod()):explore(FloorId) of
%%                C when is_integer(C) ->
%%                    C;
%%                _ ->
%%                    0
%%            end,
%%            NewCount = Count + Num * Explore,
%%            rank_listener:handle(days_adventure, Role, #{count => NewCount}),
%%            var:set_var(Role, acc, ?var_adventure_room, NewCount);
%%        _ ->
%%            Role
%%    end;
acc_room_num(Role, FloorId, Num) ->
    ?ERR("错误的探索房间数量 ~w ~w", [FloorId, Num]),
    Role.

%% 记录每个事件参与率
log_save_task(Role = #role{lev = Lev}, EvtType, Status) ->
    case evt_type_id(EvtType) of
        0 -> pass;
        _ ->
            log:save(task, {Role, Status, evt_type_id(EvtType), atom_to_binary(EvtType, unicode), 97, ?LS("神界冒险"), util:fbin("lev:~w", [Lev])})
    end.

%% @doc 设置使用伙伴
-spec set_use_partner(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
set_use_partner(Role = #role{m_adventure = MAdventure = #m_adventure{plist = PList}}, PId) ->
    case lists:keyfind(PId, #partner.id, PList) of 
        #partner{all_attr = #attr{hp = 0}} ->
            {false, ?T("不能设置死亡伙伴")};
        #partner{} ->
            NRole = Role#role{m_adventure = MAdventure#m_adventure{partner_id = PId}},
            {ok, NRole};
        _ ->
            {false, ?T("伙伴不存在")}
    end.

%% @doc 设置伙伴
-spec set_partners(#role{}, list()) -> {ok, #role{}} | {false, bitstring()}.
set_partners(Role = #role{lev = Lev, m_adventure = MAdventure = #m_adventure{laste_num = LastNum, plist = []}}, PIds) ->
    case Lev >= adventure_data:get_const(open_lev) of 
        true -> 
            case calc_partners(PIds, Role, []) of 
                {false, Reason} ->
                    {false, Reason};
                {ok, PList = [#partner{id = Id} | _]} ->
                    {StartTime, EndTime} = adventure_mgr:calc_time(),
                    NRole = init_adventure( Role#role{m_adventure = MAdventure#m_adventure{plist = PList, shop_list = [], start_time = StartTime, end_time = EndTime, bag_list = [], partner_id = Id}} ),
                    push_partners(NRole),
                    %% adventure_mine_mgr:sync_role(NRole),
                    {ok, NRole, LastNum}
            end;
        _ ->
            {false, ?T("等级不足")}
    end;
set_partners(_Role, _PIds) ->
    {false, ?T("伙伴已设置完成")}.


calc_partners([], _Role, []) ->
    {false, ?T("至少上阵一个伙伴")};
calc_partners([], _Role, PList) ->
    {ok, PList};
calc_partners([Id | T], Role, PList) ->
    case partner_lib:get_partner(Role, Id) of 
        false ->
            {false, ?T("没有找到伙伴")};
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄不能参与该玩法")};
        Partner = #partner{bid = Bid, all_attr = Attr = #attr{hp = Hp, hp_max = HpMax}} ->
            case lists:keymember(Bid, #partner.bid, PList) of 
                true ->
                    {false, ?T("不能使用重复伙伴")};
                false ->
                    calc_partners(T, Role, [Partner#partner{all_attr = Attr#attr{hp = max(Hp, HpMax)}} | PList])
            end 
    end.

%% @doc buff使用
-spec use_skill(#role{}, SId::pos_integer(), Val::pos_integer()) -> {false, binary()} | {ok, #role{}}.
use_skill(Role = #role{m_adventure = #m_adventure{skill_list = SkillList, skill_used = SkillUsed}}, SId, Val) ->
    case lists:keyfind(SId, 1, SkillList) of
        {SId, Num} when Num > 0 ->
            SkillData = adventure_data:get_skill(SId),
            UsedNum = list_util:keyfind(SId, SkillUsed, 0),
            MaxNum = maps:get(max_num, SkillData, 0),
            case MaxNum =:= 0 orelse MaxNum > UsedNum of
                true ->
                    do_use_skill(Role, SId, Num, Val, SkillData);
                _ ->
                    {false, ?T("该祝福已达到本轮最大使用上限")}
            end;
        _ ->
            {false, ?T("暂无该祝福，继续冒险即可发现噢~")}
    end.
do_use_skill(Role = #role{m_adventure = MAdventure = #m_adventure{skill_list = SkillList, shop_list = ShopList, skill_used = SkillUsed}}, SkillId, BuffNum, _Val, #{name := SName, effect := [{shop, Group, N}]}) ->
    N1 = length(ShopList),
    Fun = fun(I, {GoodListT, ShopListT}) ->
            {Id,_} = adventure_action:rand_good(ShopListT, adventure_data:exch_group({Group,I})),
            #{pay_type := PayType, pay_val := PayVal, bid := Bid, num := Num, discount := Discount, old_val := OldVal} = adventure_data:get_exch(Id),
            GoodT = #{id=>I + N1, room_id => 0, exec_id => Id, pay_type=>PayType, pay_val=>PayVal, old_val=>OldVal, bid=>Bid, num=>Num, is_buy=>0, discount => Discount},
            {[GoodT | GoodListT], [GoodT | ShopListT]}
          end,
    {GoodList, NewShopList} = lists:foldl(Fun, {[], ShopList}, lists:seq(1,N)),
    NewSkillList = lists:keyreplace(SkillId, 1, SkillList, {SkillId, BuffNum - 1}),
    {_, UsedNum} = list_util:keyfind(SkillId, 1, SkillUsed, {SkillId, 0}),
    NewSkillUsed = lists:keystore(SkillId, 1, SkillUsed, {SkillId, UsedNum + 1}),
    sys_conn:pack_send(20631, {2, GoodList}),
    NRole = Role#role{m_adventure = MAdventure#m_adventure{shop_list = NewShopList, skill_list = NewSkillList, skill_used = NewSkillUsed}},
    notice:alert(util:fbin(?T("【召唤商人】使用成功，该商品可在冒险商店中查看"), [])),
    push_skill(NRole),
    NewRole = role_trigger:fire(#evt_adventure_item_expend_count{id = shop}, NRole),
    {ok, NewRole};
do_use_skill(Role = #role{m_adventure = MAdventure = #m_adventure{skill_list = SkillList, plist = PList, skill_used = SkillUsed}}, SkillId, Num, Val, #{name := SName, effect := [{add_hp, Per}]}) ->
    case lists:keyfind(Val, #partner.id, PList) of 
        #partner{all_attr = #attr{hp = 0}} ->
            {false, ?T("伙伴已死亡")};
        #partner{all_attr = #attr{hp = Hp, hp_max = Hp}} ->
            {false, ?T("当前英雄生命已满")};
        P = #partner{all_attr = Attr = #attr{hp = Hp, hp_max = HpMax}} ->
            NewP = P#partner{all_attr = Attr#attr{hp = Hp + round(Per * HpMax / 1000)}},
            NewPList = lists:keyreplace(Val, #partner.id, PList, NewP),
            NewSkillList = lists:keyreplace(SkillId, 1, SkillList, {SkillId, Num - 1}),
            {_, UsedNum} = list_util:keyfind(SkillId, 1, SkillUsed, {SkillId, 0}),
            NewSkillUsed = lists:keystore(SkillId, 1, SkillUsed, {SkillId, UsedNum + 1}),
            NRole = Role#role{m_adventure = MAdventure#m_adventure{plist = NewPList, skill_list = NewSkillList, skill_used = NewSkillUsed}},
            notice:alert(util:fbin(?T("【~ts】使用成功"), [SName])),
            push_skill(NRole),
            push_partners(NRole),
            NewRole = role_trigger:fire(#evt_adventure_item_expend_count{id = add_hp}, NRole),
            {ok, NewRole};
        _ ->
            {false, ?T("伙伴不存在")}
    end;
do_use_skill(Role = #role{m_adventure = MAdventure = #m_adventure{skill_list = SkillList, bag_list = BagList, room_list = RoomList, pass_num = PassNum, skill_used = SkillUsed, kill_mon = KillMon}}, SkillId, Num, Val, #{name := SName, effect := [{kill_mon}]}) ->
    case lists:keyfind(Val, #a_room.id, RoomList) of 
        #a_room{status = ?adventure_status_finish} ->
            {false, ?T("已完成")};
        Room = #a_room{status = ?adventure_status_doing, evt_id = EvtId} ->
            case adventure_data:get_evt(EvtId) of 
                #{evt_type := boss} ->
                    case [{RoomId, EvtId1} || #a_room{id = RoomId, evt_id = EvtId1, status = ?adventure_status_doing} <- RoomList, lists:member(evt_type(EvtId1), [mon, mon2, mon3, mon4])] of 
                        [] ->
                            EvtData = adventure_data:get_evt(EvtId),
                            {Items, _RatioItems} = evt_drop(Role, EvtData),
                            AllGL = format:val_to_gain(Items, adventure),
                            case role_gain:do_notice(Role, AllGL) of 
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role0} ->
                                    NewRoom = Room#a_room{status = ?adventure_status_finish},
                                    NewRoomList = lists:keyreplace(Val, #a_room.id, RoomList, NewRoom),
                                    NewSkillList = lists:keyreplace(SkillId, 1, SkillList, {SkillId, Num - 1}),
                                    NewBagList = item_lib:merge(Items, BagList),
                                    {_, UsedNum} = list_util:keyfind(SkillId, 1, SkillUsed, {SkillId, 0}),
                                    NewSkillUsed = lists:keystore(SkillId, 1, SkillUsed, {SkillId, UsedNum + 1}),
                                    Role1 = Role0#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, is_kill_boss = ?true, skill_list = NewSkillList, bag_list = NewBagList, pass_num = PassNum + 1, skill_used = NewSkillUsed, kill_mon = KillMon + 1}},
                                    NRole = room_finish(Role1, NewRoom),
                                    notice:alert(util:fbin(?T("【~ts】使用成功"), [SName])),
                                    push_skill(NRole),
                                    push_round_reward(NRole),
                                    NewRole = role_trigger:fire(#evt_adventure_item_expend_count{id = kill_mon}, NRole),
                                    {ok, NewRole}
                            end;
                        _ ->
                            {false, ?T("请先击杀守卫")}
                    end;
                #{evt_type := EvtType} when EvtType =:= mon orelse EvtType =:= mon2 orelse EvtType =:= mon3 orelse EvtType =:= mon4 ->
                    EvtData = adventure_data:get_evt(EvtId),
                    {Items, _RatioItems} = evt_drop(Role, EvtData),
                    AllGL = format:val_to_gain(Items, adventure),
                    case role_gain:do_notice(Role, AllGL) of 
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role0} ->
                            NewRoom = Room#a_room{status = ?adventure_status_finish},
                            NewRoomList = lists:keyreplace(Val, #a_room.id, RoomList, NewRoom),
                            NewSkillList = lists:keyreplace(SkillId, 1, SkillList, {SkillId, Num - 1}),
                            NewBagList = item_lib:merge(Items, BagList),
                            {_, UsedNum} = list_util:keyfind(SkillId, 1, SkillUsed, {SkillId, 0}),
                            NewSkillUsed = lists:keystore(SkillId, 1, SkillUsed, {SkillId, UsedNum + 1}),
                            Role1 = Role0#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, skill_list = NewSkillList, bag_list = NewBagList, pass_num = PassNum + 1, skill_used = NewSkillUsed, kill_mon = KillMon + 1}},
                            NRole = room_finish(Role1, NewRoom),
                            notice:alert(util:fbin(?T("【~ts】使用成功"), [SName])),
                            push_skill(NRole),
                            push_round_reward(NRole),
                            NewRole = role_trigger:fire(#evt_adventure_item_expend_count{id = kill_mon}, NRole),
                            {ok, NewRole}
                    end;
                _ ->
                    {false, ?T("事件类型不对")}
            end;
        _ ->
            {false, ?T("房间数据不存在")}
    end;
do_use_skill(_Role, _BuffId, _Num, _Val, _Data) ->
    {false, ?T("配置数据不存在")}.

%% @doc 购买商品
-spec buy(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
buy(Role = #role{m_adventure = MAdventure = #m_adventure{shop_list = ShopList}}, Id) ->
    case maps_util:keyfind(ShopList, id, Id) of 
        {ok, D = #{exec_id := ExecId, is_buy := 0, pay_type := PayType, pay_val := PayVal, bid := Bid, num := Num}} ->
            GL0 = format:val_to_loss([{PayType, PayVal}], adventure),
            GL1 = format:val_to_gain([{Bid, Num}], adventure),
            GL = GL0 ++ GL1,
            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_text}) of 
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NewD = D#{is_buy := 1},
                    NewShopList = [NewD | maps_util:keydelete(ShopList, id, Id)],
                    NRole = Role1#role{m_adventure = MAdventure#m_adventure{shop_list = NewShopList}},
                    log:log_gain(GL, Role, NRole, ?log_adventure, util:fbin("神秘商人:id:~w itembid:~w", [ExecId, Bid])),
                    log_save_task(NRole, shop, 1),
                    push_base(NRole),
                    NewRole = role_trigger:fire(#evt_adventure_trade_count{}, NRole),
                    {ok, NewRole}
            end;
        #{} ->
            {false, ?T("商品已购买")};
        _ ->
            {false, ?T("商品不存在")} 
    end.

%% 事件类型定义ID，用于记录日志
evt_type_id(null) -> 0;
evt_type_id(buff) -> 1;
evt_type_id(boss) -> 2;
evt_type_id(finger_guessing) -> 3;
evt_type_id(box) -> 4;
evt_type_id(mon) -> 5;
evt_type_id(npc) -> 6;
evt_type_id(answer) -> 7;
evt_type_id(next) -> 9;
evt_type_id(effect) -> 10;
evt_type_id(freebox) -> 12;
evt_type_id(npc2) -> 13;
evt_type_id(shop) -> 14;
evt_type_id(mon2) -> 17;
evt_type_id(mon3) -> 18;
evt_type_id(mon4) -> 19;
evt_type_id(skill) -> 20;
evt_type_id(_) -> 0.

%% 是否活动期间
is_open_holiday(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7005_rank_adventure, ?hd_97005_rank_adventure, ?hd_997005_rank_adventure]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end.
