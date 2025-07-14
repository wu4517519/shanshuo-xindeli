%%----------------------------------------------------
%% "星命塔"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(star_tower).
-export([
    init/0
    ,login/1
    ,info/1
    ,get_awrad/2
    ,share/2
    ,buy_count/1
    ,auto_combat/2
    ,combat/2
    ,combat_over/4
    ,tower/1
    ,fire/2
    ,get_ranks/0
    ,save_repair_status/1
    ,repair_reward/1
]).
-export([
    gm_open/2
]).
-include("common.hrl").
-include("role.hrl").
-include("star.hrl").
-include("dungeon.hrl").
-include("var.hrl").
-include("combat.hrl").
-include("vip.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("rank.hrl").
-include("gain.hrl").
-include("formation.hrl").
-include("unit.hrl").

%% @doc GM命令 星命塔全开
-spec gm_open(#role{}, pos_integer()) -> #role{}.
gm_open(Role = #role{m_star_tower = Tower}, Tower2) ->
    Role#role{m_star_tower = Tower#m_star_tower{max_tower = min(Tower2, lists:max(star_tower_data:get_list()))}}.

%% @doc 初始化
-spec init() -> #m_star_tower{}.
init() -> #m_star_tower{}.

%% @doc 登陆
-spec login(#role{}) -> {ok, #role{}}.
login(RoleT = #role{m_star_tower = MStarTower = #m_star_tower{max_tower = MaxTower, award_list = List}}) ->
    Role = ref_data(RoleT),

    AllList = star_tower_data:get_all_first_award(),
    NewList = [{Id, list_util:keyfind(Id, List, ?star_tower_award_none)} || Id <- AllList],
    {NewList2, _} = do_ref_first_award(MaxTower, NewList),
    {ok, Role1} = save_repair_status(Role),
    {ok, Role1#role{m_star_tower = MStarTower#m_star_tower{award_list = NewList2}}}.

%% 保存当前补尝状态 
save_repair_status(all) ->
    role_group:apply(world, {?MODULE, save_repair_status, []});
save_repair_status(Role = #role{m_star_tower = #m_star_tower{award_list = List}}) ->
    {ok, NRole} =
    case var:get_var(Role, other, ?var_other_star_tower_repair_reward_num, -1) of 
        -1 -> %% 未记录过
            Num = length([1 || {Id, ?star_tower_award_finish} <- List, lists:member(Id, [25, 31])]),
            {ok, var:set_var(Role, other, ?var_other_star_tower_repair_reward_num, Num)};
        _ ->
            {ok, Role}
    end,
    repair_reward(NRole).

%% 补尝处理
repair_reward(all) ->
    role_group:apply(world, {?MODULE, repair_reward, []});
repair_reward(Role = #role{id = RoleId}) ->
    case var:get_var(Role, other, ?var_other_star_tower_repair_reward_flag, 0) of 
        0 ->
            %% 记录状态数量 - 后台日志导出已领数量 = 需补数量
            case var:get_var(Role, other, ?var_other_star_tower_repair_reward_num, 0) - star_tower_data:reward_role(RoleId) of
                N when N > 0 ->
                    ?INFO("角色[~ts ~w] 补尝 10453 数量: ~w", [Role#role.name, RoleId, N]),
                    Items = [{10453, N}],
                    {ok, NewRole} = mail:add(Role, {?T("试练塔奖励调整补偿"), ?T("亲爱的冒险者大人:
        游戏于2月6日版本更新后调整了试练塔玩法250层与310层的阶段奖励内容，由于您在之前已领取了对应奖励，以下为补发您的调整后增加的奖励，祝您游戏愉快"), [], Items, ?LS("试练塔奖励调整补偿")}),
                    {ok, var:set_var(NewRole, other, ?var_other_star_tower_repair_reward_flag, N)};
                _ ->
                    {ok, var:set_var(Role, other, ?var_other_star_tower_repair_reward_flag, 99)} 
            end;
        _ ->
            {ok, Role}
    end.

%% 处理5点变量转0点
ref_data(Role) ->
    Role1 = misc:five_data_to_zero(Role, ?var_day_five_star_tower_combat_count, ?var_day_star_tower_combat_count),
    Role2 = misc:five_data_to_zero(Role1, ?var_day_five_star_tower_buy_count, ?var_day_star_tower_buy_count),
    Role2.


do_ref_first_award(Role = #role{m_star_tower = MStarTower = #m_star_tower{max_tower = MaxTower, award_list = List}}) ->
    {NewList, RefList} = do_ref_first_award(MaxTower, List),
    push_star_tower_first_award_ref(RefList),
    Role#role{m_star_tower = MStarTower#m_star_tower{award_list = NewList}}.
do_ref_first_award(MaxTower, List) ->
    Fun = fun({Id, Status}, {Acc, Acc2}) ->
        case Status == ?star_tower_award_none of
            true ->
                case star_tower_data:get_first_award_tower(Id) of
                    NeedTower when MaxTower >= NeedTower ->
                        {[{Id, ?star_tower_award_award} | Acc], [{Id, ?star_tower_award_award} | Acc2]};
                    _ ->
                        {[{Id, Status} | Acc], Acc2}
                end;
            _ ->
                {[{Id, Status} | Acc], Acc2}
        end
          end,
    lists:foldl(Fun, {[], []}, List).

%% @doc 领取首通奖励
-spec get_awrad(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_awrad(Role = #role{m_star_tower = MStarTower = #m_star_tower{award_list = List}}, Id) ->
    case lists:keyfind(Id, 1, List) of
        {_, ?star_tower_award_none} ->
            {false, ?T("奖励不可领取")};
        {_, ?star_tower_award_finish} ->
            {false, ?T("奖励已领取")};
        {_, ?star_tower_award_award} ->
            Award = star_tower_data:get_first_award(Id),
            Gain = format:val_to_gain(Award, star_tower_get_awrad),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?log_star_tower_first_award, util:fbin(?T("领取阶段奖励~w"), [Id])),
                    NewList = lists:keystore(Id, 1, List, {Id, ?star_tower_award_finish}),
                    push_star_tower_first_award_ref([{Id, ?star_tower_award_finish}]),
                    Notice = star_tower_data:get_first_notice(Id),
                    case Notice of
                        <<>> -> ok;
                        _ ->
                            try
                                Msg = util:fbin(Notice, [Role#role.name]),
                                notice:broadcast(rumor_left_top, Msg)
                            catch
                                _ : _ -> ok
                            end
                    end,
                    {ok, NRole#role{m_star_tower = MStarTower#m_star_tower{award_list = NewList}}};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("参数错误")}
    end.

push_star_tower_first_award_ref(L) ->
    sys_conn:pack_send(11329, {L}).

%% @doc 星命塔触发解锁
-spec fire(#role{}, term()) -> {ok, #role{}}.
fire(Role = #role{m_dungeon = #m_dungeon{max_dun_id = DunId}, m_star_tower = #m_star_tower{max_tower = Topwer}}, #evt_dungeon_pass{dungeon_id = DunId}) ->
    case star_tower_data:get_limit_dun_id(1) of
        DunId ->
            Count = var:get_var(Role, day, ?var_day_star_tower_combat_count, ?star_day_free_count),
            BuyCount = var:get_var(Role, day, ?var_day_star_tower_buy_count, 0),
            role:pack_send(11320, {?true, <<>>, Topwer, Count, BuyCount});
        _ ->
            ok
    end;
fire(_Role, _Evt) ->
    ok.

%% @doc 星命塔信息
-spec info(#role{}) -> {false, binary()} | tuple().
info(Role = #role{m_star_tower = #m_star_tower{max_tower = Topwer, award_list = List}}) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            Count = var:get_var(Role, day, ?var_day_star_tower_combat_count, ?star_day_free_count),
            BuyCount = var:get_var(Role, day, ?var_day_star_tower_buy_count, 0),
            {Topwer, Count, BuyCount, List}
    end.

%% @doc 获取排行榜排名前三的数据
-spec get_ranks() -> list().
get_ranks() ->
    #rank{list = L} = rank_mgr:lookup(?rank_star_tower),
    [{Rid, SrvId, Name, Idx, Tower} || #rank_rc{rid = Rid, srv_id = SrvId, name = Name, idx = Idx, val1 = Tower} <- L, Idx =< 3, Idx >= 1].

%% @doc 切磋分享
-spec share(#role{}, tuple()) -> ok.
share(Role = #role{name = Name}, {ReplayId, ChannelId, Tower}) ->
    TowerName = util:format_ex(?T("试炼塔第~w层"), [Tower]),
    Msg = util:format_ex(?T("试炼塔通关录像分享~s点击可观看"),
        [color:format({combat_replay, {Name, TowerName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, len => 0, msg => Msg}),
    ok.

%% @doc 购买星命塔挑战次数
-spec buy_count(#role{}) -> {false, binary()} | {ok, #role{}, pos_integer()}.
buy_count(Role = #role{m_vip = #m_vip{lev = Lev}}) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            Count = var:get_var(Role, day, ?var_day_star_tower_combat_count, ?star_day_free_count),
            BuyCount = var:get_var(Role, day, ?var_day_star_tower_buy_count, 0),
            CanBuy = star_tower_data:get_buy_count(Lev),
            if
                BuyCount >= CanBuy -> {false, ?T("购买次数已用完")};
                true ->
                    Expend = star_tower_data:get_buy_count_expend(BuyCount + 1),
                    GL = format:val_to_loss(Expend, star_tower_buy_count),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?log_star_tower, util:fbin("第~w次购买试炼塔次数,剩余~w次", [BuyCount+1, Count+1])),
                            NRole1 = var:set_var(NRole, day, ?var_day_star_tower_combat_count, Count + 1),
                            NRole2 = var:set_var(NRole1, day, ?var_day_star_tower_buy_count, BuyCount + 1),
                            {ok, NRole2, Count + 1, BuyCount + 1};
                        _ ->
                            {false, ?T("资产不足")}
                    end
            end
    end.

%% @doc 扫荡星命塔
-spec auto_combat(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}, list()}.
auto_combat(Role = #role{m_star_tower = #m_star_tower{max_tower = MaxTower}, m_vip = #m_vip{lev = VipLev}}, Tower) ->
    case Tower>MaxTower andalso Tower > 0 of
        true -> {false, ?T("通关后才能扫荡")};
        _ ->
            Count = var:get_var(Role, day, ?var_day_star_tower_combat_count, ?star_day_free_count),
            BuyCount = var:get_var(Role, day, ?var_day_star_tower_buy_count, 0),
            case Count =< 0 of
                true ->
                    CanBuy = star_tower_data:get_buy_count(VipLev),
                    case BuyCount >= CanBuy of
                        true -> {false, ?T("次数不足")};
                        _ ->
                            Expend = star_tower_data:get_buy_count_expend(BuyCount + 1),
                            {_, _, _, Award} = star_tower_data:get_award(Tower),
                            Loss = format:val_to_loss(Expend, star_tower_auto),
                            GL = format:val_to_gain(Award, star_tower_auto),
                            case role_gain:do_notice(Role, GL ++ Loss) of
                                {ok, NRole} ->
                                    log:log_gain(GL ++ Loss, Role, NRole, ?log_star_tower, util:fbin("消耗钻石扫荡试炼塔~w层,今日已购次数:~w", [Tower, BuyCount+1])),
                                    VarRole = var:set_var(NRole, day, ?var_day_star_tower_buy_count, BuyCount+1),
                                    NewRole = role_trigger:fire(#evt_star_tower_pass{tower = Tower}, VarRole),
                                    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("试炼塔")}),
                                    {ok, NewRole, Count, BuyCount+1};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg}
                            end
                    end;
                _ ->
                    case check_can_combat(Role, Tower) of
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {_, _, _, Award} = star_tower_data:get_award(Tower),
                            GL = format:val_to_gain(Award, star_tower_auto),
                            case role_gain:do_notice(Role, GL) of
                                {ok, NRole} ->
                                    log:log_gain(GL, Role, NRole, ?log_star_tower, util:fbin("扫荡试炼塔~w层,剩余次数:~w", [Tower, Count-1])),
                                    VarRole = var:set_var(NRole, day, ?var_day_star_tower_combat_count, Count-1),
                                    NewRole = role_trigger:fire(#evt_star_tower_pass{tower = Tower}, VarRole),
                                    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("试炼塔")}),
                                    {ok, NewRole, Count - 1, BuyCount};
                                _ ->
                                    {false, ?T("扫荡失败")}
                            end
                    end
            end
    end.

%% @doc 挑战星命塔
-spec combat(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
combat(Role = #role{lev = Lev, power = Power, ui_combat_type = UICombatType, m_star_tower =  MStarTower = #m_star_tower{max_tower = MaxTower}}, Tower) ->
    case check_can_combat(Role, Tower) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case check_combat_skip(Role, Tower) of
                true ->
                    do_skip_combat_over(Role, Tower);
                _ ->
                    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_STAR_TOWER),
                    FormationLev = formation_lib:get_formation_lev(Role, FormationType),
                    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
                    AtkGroup1 = combat_lib:gen_fight_objects(Role, FightPos),
                    AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_STAR_TOWER) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup1,

                    DefPower = star_tower_data:get_power(Tower),
                    UnitId = star_tower_data:get_unit_id(Tower),
                    case unit_data:get(UnitId) of
                        #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} ->
                            case unit_monster:gen_fight_objects(Lev, UnitId) of
                                [DefendList | _] ->
                                    {ok, CRole0} = role_convert:do(combat_role, Role),
                                    CRole = case UICombatType == ?COMBAT_TYPE_TOWER of
                                                true -> CRole0;
                                                _ -> CRole0#combat_role{auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false, is_auto = true, is_offline = true, conn_pid = 0}
                                            end,
                                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{Tower, date:unixtime()}]},
                                        ext_args => [{cli_ext_args, [Tower]}, {is_show_panel, false}, {save_replay, true}],
                                        formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}],
                                        target_role_name => TarName,
                                        attack_power => Power, defend_power => DefPower, combat_role => CRole},
                                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_TOWER, AtkGroup, [DefendList], Args) of
                                        {false, Reason} ->
                                            {false, Reason};
                                        {ok, _ComPid} ->
                                            log:save(task, {Role, 0, Tower, util:fbin(?T("第~w层"), [Tower]), 96, ?LS("试炼塔"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                                            {ok, Role}
                                    end;
                                _ ->
                                    {false, ?T("怪物配置有问题")}
                            end;
                        _ ->
                            {false, ?T("怪物不存在")}
                    end
            end
    end.

%% 判断是否跳过战斗
check_combat_skip(#role{m_star_tower  = #m_star_tower{max_tower = MaxTower}}, Tower) when Tower =< MaxTower ->
    false;
check_combat_skip(Role, Tower) ->
    case Tower =< star_tower_data:get_constant(monster_run_floor_condition) of
        true ->
            DefPower = star_tower_data:get_power(Tower),
            RolePower = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_STAR_TOWER),
            LimitRio = star_tower_data:get_constant(monster_run_battlenum_condition),
            case RolePower >= (DefPower * LimitRio / 1000) of
                true ->
                    Pro = star_tower_data:get_constant(monster_run_probability),
                    case util:rand_per_mille(Pro) of
                        true -> true;
                        _ -> false
                    end;
                _ -> false
            end;
        _ ->
            false
    end.
%% 跳过战斗结算处理
do_skip_combat_over(Role = #role{m_star_tower =  MStarTower = #m_star_tower{max_tower = MaxTower}}, Tower) ->
    {FirstDropId, Items0, FirstOpenHonor, Award} = star_tower_data:get_award(Tower),
    Items1 =
        case drop_lib:common_drop(Role, FirstDropId) of
            [{_, DropItems, _, _}] -> [{Bid,Val} || {Bid,_,Val} <- DropItems];
            _ -> []
        end,
    IsNewTower = MaxTower+1 == Tower,
    NewMaxTower = util:if_true(IsNewTower, MaxTower+1, MaxTower),
    AllAward = util:if_true(IsNewTower, Items1++Items0++Award, Award),
    Role2 = util:if_true(IsNewTower, do_add_honor(Role, FirstOpenHonor, Tower), Role),
    Count = var:get_var(Role2, day, ?var_day_star_tower_combat_count, ?star_day_free_count),
    {Role3, NewCount} =
        case IsNewTower of
            true ->
                {Role2, Count};
            _ -> {var:set_var(Role2, day, ?var_day_star_tower_combat_count, Count-1), Count-1}
        end,
    {ok, DropRole, _} = drop_lib:gain_combat_drop(Role3, #combat{}, ?COMBAT_RESULT_WIN, AllAward, ?LS("试炼塔首通奖励"), util:fbin("试炼塔层数:~w", [Tower])),
    PushItem = util:if_true(IsNewTower, Items1++Items0, []),
    role:pack_send(Role, 11323, {?COMBAT_RESULT_WIN, NewMaxTower, Tower, 0, NewCount, PushItem, Award, <<>>, [], 0, ?true}),
    FireRole = DropRole#role{m_star_tower = MStarTower#m_star_tower{max_tower = NewMaxTower}},
    FirstAwardRole = do_ref_first_award(FireRole),
    NRole1 = gift_trigger:fire(FirstAwardRole, tower_pass, []),
    NewRole = role_trigger:fire([#evt_star_tower_pass{tower = Tower}, #evt_star_tower_floor_pass{}, #r_evt_star_tower_floor{}], NRole1),
    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("试炼塔")}),
    log:save(task, {NewRole, 1, Tower, util:fbin(?T("第~w层"), [Tower]), 96, ?LS("试炼塔"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),

    {ok, NewRole}.

%% @doc 星命塔结算
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role = #role{m_star_tower =  MStarTower = #m_star_tower{max_tower = MaxTower}},
    #combat_result{result = ?COMBAT_RESULT_WIN, replay_id = ReplayId, hurt_statistics = HurtStatistics}, Combat = #combat{target_role_name = TargetName}, {Tower, StarTime}) ->
    {FirstDropId, Items0, FirstOpenHonor, Award} = star_tower_data:get_award(Tower),
    Items1 =
    case drop_lib:common_drop(Role, FirstDropId) of
        [{_, DropItems, _, _}] -> [{Bid,Val} || {Bid,_,Val} <- DropItems];
        _ -> []
    end,
    IsNewTower = MaxTower+1 == Tower,
    Time = date:unixtime() - StarTime,
    NewMaxTower = util:if_true(IsNewTower, MaxTower+1, MaxTower),
    AllAward = util:if_true(IsNewTower, Items1++Items0++Award, Award),
    Role2 = util:if_true(IsNewTower, do_add_honor(Role, FirstOpenHonor, Tower), Role),
    do_ref_replay(Role2, ReplayId, Tower, Time, MaxTower),
    Count = var:get_var(Role2, day, ?var_day_star_tower_combat_count, ?star_day_free_count),
    {Role3, NewCount} =
    case IsNewTower of
        true ->
            {Role2, Count};
        _ -> {var:set_var(Role2, day, ?var_day_star_tower_combat_count, Count-1), Count-1}
    end,
    {ok, DropRole, _} = drop_lib:gain_combat_drop(Role3, Combat, ?COMBAT_RESULT_WIN, AllAward, ?LS("试炼塔首通奖励"), util:fbin("试炼塔层数:~w", [Tower])),
    PushItem = util:if_true(IsNewTower, Items1++Items0, []),
    role:pack_send(Role, 11323, {?COMBAT_RESULT_WIN, NewMaxTower, Tower, Time, NewCount, PushItem, Award, TargetName, HurtStatistics, ReplayId, ?false}),
    FireRole = DropRole#role{m_star_tower = MStarTower#m_star_tower{max_tower = NewMaxTower}},
    FirstAwardRole = do_ref_first_award(FireRole),
    NRole1 = gift_trigger:fire(FirstAwardRole, tower_pass, []),
    NewRole = role_trigger:fire([#evt_star_tower_pass{tower = Tower}, #evt_star_tower_floor_pass{}, #r_evt_star_tower_floor{}], NRole1),
    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("试炼塔")}),
    log:save(task, {NewRole, 1, Tower, util:fbin(?T("第~w层"), [Tower]), 96, ?LS("试炼塔"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
    rank_listener:handle(star_tower, NewRole, #{time => Time}),
    ReplayRole = role_replay_timer:add_timer_replay(NewRole, ReplayId, ?minu_s, ?COMBAT_TYPE_TOWER),
    {ok, ReplayRole};
combat_over(Role, #combat_result{hurt_statistics = HurtStatistics, replay_id = ReplayId}, #combat{target_role_name = TargetName}, {Tower, _}) ->
    ReplayRole = role_replay_timer:add_timer_replay(Role, ReplayId, ?minu_s, ?COMBAT_TYPE_TOWER),
    NewRole1 = var:set_var(ReplayRole, other, ?var_other_tower_loss_count, var:get_var(ReplayRole, other, ?var_other_tower_loss_count, 0) + 1),
    NewRole2 = gift_trigger:fire(NewRole1, tower_loss_every, []),
    role:pack_send(Role, 11323, {?COMBAT_RESULT_LOSE, 0, 0, 0, 0, [], [], TargetName, HurtStatistics, ReplayId, ?false}),
    log:save(join, {Role, ?LS("功能玩法"), ?LS("试炼塔")}),
    log:save(task, {Role, 2, Tower, util:fbin(?T("第~w层"), [Tower]), 96, ?LS("试炼塔"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
    {ok, NewRole2}.

%% @doc 当前通关星命塔最高层数
-spec tower(#role{}) -> integer().
tower(#role{m_star_tower = #m_star_tower{max_tower = MaxTower}}) ->
    MaxTower.

%% 通关记录刷新处理
do_ref_replay(Role, ReplayId, Tower, Time, MaxTower) ->
    ReplayData = to_replay_data(Role),
    star_tower_mgr:ref_repaly(Tower, ReplayData#tower_replay_data{repaly_id = ReplayId, time = Time}, MaxTower).
to_replay_data(Role = #role{id = {Rid, Sid}}) ->
    #tower_replay_data{
        rid = Rid
        ,sid = Sid
        ,name = Role#role.name
        ,face_id = Role#role.face_id
        ,power = Role#role.max_power
    }.

%% 检查是否开放了星命塔
check_open(Role) ->
    LimitId = star_tower_data:get_constant(open_floor),
    case role_misc:check_open_cond(LimitId, Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            true
    end.

%% 判断是否能挑战指定层
check_open(Role = #role{m_star_tower = #m_star_tower{max_tower = MaxTower}}, Tower) ->
    AllTower = lists:max(star_tower_data:get_list()),
    LimitDunId = star_tower_data:get_limit_dun_id(Tower),
    MaxDunId = dungeon:max_dun_id(Role),
    case check_open(Role) of
        {false, Msg} -> {false, Msg};
        _ ->
            if
                Tower > AllTower -> {false, ?T("已到达试炼塔最高层")};
                Tower < 1 -> {false, ?T("参数错误")};
                Tower > MaxTower + 1 -> {false, ?T("通关上一层解锁")};
                MaxDunId < LimitDunId ->
                    case dungeon_data:get(LimitDunId) of
                        #dungeon_data{name = Name} ->
                            {false, util:fbin(?T("需通关~ts开启"), [Name])};
                        _ ->
                            {false, ?T("开启条件未达成")}
                    end;
                true -> true
            end
    end.

%% 判断是否能够挑战
check_can_combat(Role  = #role{m_star_tower = #m_star_tower{max_tower = MaxTower}, combat_type_list = CombatTypeList}, Tower) ->
    case check_open(Role, Tower) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            Count = var:get_var(Role, day, ?var_day_star_tower_combat_count, ?star_day_free_count),
            case Count =< 0 andalso Tower =< MaxTower of
                true -> {false, ?T("挑战次数不足")};
                _ ->
                    case lists:keymember(?COMBAT_TYPE_TOWER, 1, CombatTypeList) of
                        true ->
                            {false, ?T("正在战斗中")};
                        _ ->
                            ok
                    end
            end
    end.

%% 激活称号处理
do_add_honor(Role, 0, _Tower) ->
    Role;
do_add_honor(Role, HonorId, Tower) ->
    case honor:add(Role, HonorId) of
        {ok, Role2} ->
            role:pack_send(11326, {Tower}),
            Role2;
        _ ->
            Role
    end.
