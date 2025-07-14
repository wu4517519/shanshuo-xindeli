%%----------------------------------------------------
%% 萌兽淘金
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(escort).
-export([
    init/0
    ,ready/1
    ,info/2
    ,next_list/1
    ,base_info/1
    ,ref_quality/2
    ,do/1
    ,q_finish/1
    ,reward/1
    ,time_check/2
    ,plunder_info/2
    ,plunder/2
    ,combat_over/4
    ,get_push_log_info/3
    ,atk_back/3
    ,atk_back_help/2
    ,ref_log/2
    ,five_flush/1
    ,login/1
    ,push_is_double/1
    ,time_check2/1
]).
-include("common.hrl").
-include("role.hrl").
-include("escort.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("log.hrl").
-include("partner.hrl").
-include("formation.hrl").
-include("combat.hrl").
-include("guild.hrl").
-include("avatar.hrl").
-include("say.hrl").
-include("var.hrl").
-include("activity.hrl").
-include("trigger.hrl").

%% @doc 初始化
-spec init() -> #m_escort{}.
init() -> #m_escort{quality = init_quality()}.

%% @doc 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(#role{m_escort = #m_escort{status = Status, end_time = EndTime}}) ->
    Now = date:unixtime(),
    if
        Now >= EndTime, EndTime > 0, Status == ?escort_status_join ->
            role:set_ms_timer(escort_end_timer, 1000, {?MODULE, time_check2, []});
        Now < EndTime ->
            role:set_ms_timer(escort_end_timer, (EndTime - Now) * 1000, {?MODULE, time_check2, []});
        true ->
            ok
    end,
    ok.

%% @doc 登陆处理
-spec ready(#role{}) -> {ok, #role{}}.
ready(#role{m_escort = #m_escort{status = Status, end_time = EndTime}}) ->
    Now = date:unixtime(),
    case Now >= EndTime andalso EndTime > 0 andalso Status == ?escort_status_join of
        true ->
            role:set_ms_timer(escort_end_timer, 3000, {?MODULE, time_check2, []});
        false ->
            ok
    end,
    ok.

%% @doc 玩家5点更新处理
-spec five_flush(#role{}) -> {ok, #role{}}.
five_flush(Role = #role{m_escort = MEscort}) ->
    NewRole = Role#role{m_escort = MEscort#m_escort{five_data = []}},
    base_info(NewRole),
    {ok, NewRole}.

%% 初始品质
init_quality() ->
    RandList = escort_data:const(init_base),
    {Q, _} = util:rand_list(RandList, 2),
    Q.

%% @doc 是否双倍经验
-spec push_is_double(#role{}) -> ok.
push_is_double(_Role) ->
    Flag =
    case is_double() of
        {true, EndTimes} ->
            role:set_ms_timer(escort_push_is_double, EndTimes * 1000, {?MODULE, push_is_double, []}),
            ?true;
        _ ->
            ?false
    end,
    sys_conn:pack_send(24020, {Flag}),
    ok.
is_double() ->
    Now = date:unixtime(),
    Times = escort_data:const(double_time),
    case get_double_time(Times, Now) of
        false ->
            false;
        EndTimes ->
            {true, EndTimes}
    end.
get_double_time([], _Now) ->
    false;
get_double_time([{StartTime, EndTime} | Other], Now) ->
    Time1 = date:next_diff(StartTime),
    Time2 = date:next_diff(EndTime),
    case Time2 >= Time1 of
        true ->
            get_double_time(Other, Now);
        _ ->
            Time2
    end.

%% @doc 护送信息
-spec info(#role{}, role_id()) -> ok.
info(#role{id = RoleId, power = Power}, MustId) ->
    Now = date:unixtime(),
    case get(escort_info) of
        {OldTime, List} when (Now - OldTime) < 1 ->
            sys_conn:pack_send(24000, {List});
        _ ->
            List = escort_mgr:cluster_match(RoleId, MustId, Power),
            init_timer(List),
            put(escort_info, {Now, List}),
            sys_conn:pack_send(24000, {List})
    end.

%% @doc 请求下一批可掠夺数据
-spec next_list(#role{}) -> ok.
next_list(#role{id = RoleId, power = Power}) ->
    Now = date:unixtime(),
    List = escort_mgr:cluster_match(RoleId, {0, <<>>}, Power),
    init_timer(List),
    put(escort_info, {Now, List}),
    sys_conn:pack_send(24019, {List}).

%% @doc 护送基础信息
-spec base_info(#role{}) -> ok.
base_info(#role{id = RoleId, m_escort = #m_escort{five_data = FiveDatas, status = Status, quality = Quality, end_time = EndTime}}) ->
    PlunderCount = case escort_mgr:get_escort(RoleId) of
                       #escort{plunder_lists = L} -> length(L);
                       _ -> 0
                   end,
    sys_conn:pack_send(24006, {Status,Quality, EndTime, PlunderCount, FiveDatas}),
    ok.

%% 设置定时器
init_timer(List) ->
    case lists:keysort(#escort.end_time, List) of
        [#escort{id = RId, end_time = EndTime} | _] ->
            Time = max(1, EndTime - date:unixtime()),
            role:set_ms_timer(ref_escort_info, Time * 1000, {?MODULE, time_check, [RId]});
        _ ->
            ok
    end.

%% @doc 护送定时处理
-spec time_check(#role{}, role_id()) -> {ok, #role{}}.
time_check(Role = #role{id = RoleId}, RId) ->
    {Time, List} = util:get(escort_info, {0, []}),
    List2 = lists:keydelete(RId, #escort.id, List),
    DelList = [Id || #escort{id = Id} <- List2],
    AddList = escort_mgr:match2([RoleId | DelList], RoleId),
    NewList = AddList ++ List2,
    init_timer(NewList),
    put(escort_info, {Time, NewList}),
    sys_conn:pack_send(24005, {RId, AddList}),
    {ok, Role}.

%% @doc 刷新护送品质
-spec ref_quality(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
ref_quality(#role{m_escort = #m_escort{status = ?escort_status_join}}, _Type) ->
    {false, ?T("护送已开始，不能继续刷新")};
ref_quality(#role{m_escort = #m_escort{quality = ?quality_orange}}, _Type) ->
    {false, ?T("已达最高品质，不可再刷新")};
ref_quality(Role = #role{m_escort = MEscort = #m_escort{five_data = FiveDatas, quality = Quality}}, Type) ->
    ExpendT = get_ref_quality_expend(Type),
    RefCount = list_util:keyfind(?escort_five_data_ref_count, FiveDatas, 0),
    FreeCount = escort_data:const(free_refresh_time),
    {Expend, NewRefCount} =
        if
            Type == ?escort_ref_type_2 -> {ExpendT, RefCount};
            RefCount < FreeCount -> {[], RefCount + 1};
            true -> {ExpendT, RefCount + 1}
        end,
    Loss = format:val_to_loss(Expend, escort_ref_quality),
    case role_gain:do_notice(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
        {ok, NRole} ->
            NewQuality = do_ref_quality(Quality, Type),
            log:log_gain(Loss, Role, NRole, ?log_escort, util:fbin("刷新品质, 当前次数:~w， 品质:~w  新品质:~w", [RefCount, Quality, NewQuality])),
            NewFiveDatas = lists:keystore(?escort_five_data_ref_count, 1, FiveDatas, {?escort_five_data_ref_count, NewRefCount}),
            NewRole = NRole#role{m_escort = MEscort#m_escort{quality = NewQuality, five_data = NewFiveDatas}},
            base_info(NewRole),
            {ok, NewRole};
        {false, #loss{msg = Msg}} ->
            {false, Msg}
    end.

get_ref_quality_expend(?escort_ref_type_2) -> escort_data:const(steprefresh_cost);
get_ref_quality_expend(_) -> escort_data:const(refresh_cost).

do_ref_quality(_Quality, ?escort_ref_type_2) -> ?quality_orange;
do_ref_quality(Quality, _) ->
    case escort_data:get_ref_rand_list(Quality) of
        RandList = [_ | _] ->
            {NewQuality, _} = util:rand_list(RandList, 2),
            NewQuality;
        _ ->
            ?quality_white
    end.

%% @doc 护送时间结束
-spec time_check2(#role{}) -> ok.
time_check2(_) ->
    notice_below:send(escort),
    ok.

%% @doc 发起护送
-spec do(#role{}) -> {ok, #role{}} | {false, binary()}.
do(#role{m_escort = #m_escort{status = ?escort_status_join}}) ->
    {false, ?T("已有未完成的护送，不能重复护送")};
do(Role = #role{m_escort = MEscort = #m_escort{quality = Quality, five_data = FiveDatas}}) ->
    OpenCond = escort_data:const(open_lev),
    case role_misc:check_open_cond(OpenCond, Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            EscortCount = list_util:keyfind(?escort_five_data_escort_count, FiveDatas, 0),
            case EscortCount >= ?escort_max_count of
                false ->
                    Now = date:unixtime(),
                    DoTime = escort_data:get_do_time(Quality),
                    NewFiveDats = lists:keystore(?escort_five_data_escort_count, 1, FiveDatas, {?escort_five_data_escort_count, EscortCount + 1}),
                    EscortData = to_escort_data(Role, Quality, Now + DoTime),
                    ets:insert(escort_data, EscortData),
                    dets:insert(escort_data, EscortData),
                    Role1 = Role#role{m_escort = MEscort#m_escort{five_data = NewFiveDats, status = ?escort_status_join, end_time = Now + DoTime}},
                    NewRole = role_trigger:fire(#evt_escort_enter{}, Role1),
                    base_info(NewRole),
                    role:set_ms_timer(escort_end_timer, DoTime * 1000, {?MODULE, time_check2, []}),
                    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("护送")}),
                    do_notice(Role, Quality),
                    {ok, NewRole};
                _ ->
                    {false, ?T("本日雇佣次数为0，请明天再来吧！")}
            end
    end.
do_notice(Role = #role{id = {Rid, Sid}}, Quality) when Quality >= ?quality_purple ->
    case sys_env:get(group_id) of
        0 ->
            Name = escort_data:get_name(Quality),
            Msg = color:msg(?T("~ts在萌兽夺宝玩法中雇佣的~ts正在路上，四处的人对它虎视眈眈!~ts"), [{role, Role#role.name}, {string, {Quality, Name}}, {href, {?click_type_escort_quality, green, [Rid, Sid], ?T("【我要掠夺】")}}]),
            notice:broadcast(rumor, Msg);
        _ ->
            Name = escort_data:get_name(Quality),
            Msg = color:msg(?T("~ts在萌兽夺宝玩法中雇佣的~ts正在路上，四处的人对它虎视眈眈!~ts"), [{kf_name, {Rid, Sid}, Role#role.name}, {string, {Quality, Name}}, {href, {?click_type_escort_quality, green, [Rid, Sid], ?T("【我要掠夺】")}}]),
            cluster_group:group_cast(notice, broadcast, [rumor, Msg])
    end;
do_notice(_Role, _Quality) -> ok.

to_escort_data(#role{id = Id, guild_bag = #guild_bag{id = Gid, name = GName}, name = Name}, Quality, EndTime) ->
    #escort{id = Id, gid = Gid, name = Name, quality = Quality, end_time = EndTime, gname = GName}.

%% @doc 快速完成
-spec q_finish(#role{}) -> {ok, #role{}, pos_integer()} | {false, binary()}.
q_finish(#role{m_escort = #m_escort{status = ?escort_status_none}}) ->
    {false, ?T("没有进行中的护送, 不能快速完成")};
q_finish(Role = #role{id = RoleId, m_escort = MEscort = #m_escort{quality = Quality, end_time = EndTime}}) ->
    Now = date:unixtime(),
    Time = EndTime - Now,
    case Time > 0 of
        true ->
            Expend = escort_data:get_finish_expend(Time),
            Loss = format:val_to_loss(Expend, escort_q_finish),
            Award = get_award(Role, Quality),
            GainAward = case is_double() of
                            {true, _} -> [{ItemId, ItemNum * 2} || {ItemId, ItemNum} <- Award];
                            _ -> Award
                        end,
            Gain = format:val_to_gain(GainAward, escort_q_finish),
            case role_gain:do_notice(Role, Loss ++ Gain) of
                {ok, NRole} ->

                    escort_mgr:info({delete, RoleId}),

                    log:log_gain(Loss ++ Gain, Role, NRole, ?log_escort, util:fbin("快速完成，品质:~w， 剩余时间:~w", [Quality, Time])),
                    NQuality = init_quality(),
                    NewRole = NRole#role{m_escort = MEscort#m_escort{status = ?escort_status_none, quality = NQuality, end_time = Now}},
                    base_info(NewRole),
                    util:unset_timer(escort_end_timer),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("当前护送可完成, 无需支付")}
    end.

get_award(#role{id = RoleId, lev = Lev}, Quality) ->
    Award = escort_data:get_award({Quality, Lev}),
    case Quality >= escort_data:const(quality_protect) of
        true -> Award;
        _ ->
            PlunderCount = case escort_mgr:get_escort(RoleId) of
                               #escort{plunder_lists = L} -> min(?escort_max_mon_plunder_limit, length(L));
                               _ -> 0
                           end,
            PlunderAward = escort_data:get_plunder_award({Quality, Lev}),
            F = fun({Id, Num}, Acc) ->
                DelNum = list_util:keyfind(Id, PlunderAward, 0),
                [{Id, Num - DelNum * PlunderCount} | Acc]
            end,
            lists:foldl(F, [], Award)
    end.



%% @doc 领取奖励
-spec reward(#role{}) -> {ok, #role{}} | {false, binary()}.
reward(#role{m_escort = #m_escort{status = ?escort_status_none}}) ->
    {false, ?T("没有可领取的奖励")};
reward(Role = #role{id = RoleId, m_escort = MEscort = #m_escort{quality = Quality, end_time = EndTime}}) ->
    Now = date:unixtime(),
    Time = EndTime - Now,
    case Time =< 0 of
        true ->
            Award = get_award(Role, Quality),
            GainAward = case is_double() of
                            {true, _} -> [{ItemId, ItemNum * 2} || {ItemId, ItemNum} <- Award];
                            _ -> Award
                        end,
            Gain = format:val_to_gain(GainAward, escort_reward),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    escort_mgr:info({delete, RoleId}),
                    log:log_gain(Gain, Role, NRole, ?log_escort, util:fbin("快速完成，品质:~w", [Quality])),
                    NQuality = init_quality(),
                    NewRole = NRole#role{m_escort = MEscort#m_escort{status = ?escort_status_none, quality = NQuality, end_time = Now}},
                    base_info(NewRole),
                    util:unset_timer(escort_end_timer),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("护送未完成，不能领取")}
    end.

%% @doc 掠夺信息
-spec plunder_info(#role{}, role_id()) -> tuple().
plunder_info(Role, RoleId = {_, RoleServerId}) ->
%%    case escort_mgr:get_escort(RoleId) of
    case cluster_lib:call(RoleServerId, escort_mgr, get_escort, [RoleId]) of
        #escort{quality = Quality} ->
%%            case role_robot:get_role(RoleId) of
            case cluster_lib:call(RoleServerId, role_robot, get_role, [RoleId]) of
                {ok, Robot = #role_robot{gname = GuildName, gid = Gid, id = RoleId, lev = Lev, m_formation = #m_formation{all_lineups = AllLine, use_lineup = Id}, face_id = FaceId, power = Power, partners = Partners, name = Name}} ->
                    #formation_lineup{pos_info = PosInfo, type = FormationType} = lists:keyfind(Id, #formation_lineup.id, AllLine),
                    FormationLev = formation_lib:get_formation_lev(Robot, FormationType),
                    PushList = get_robot_pos_info(PosInfo, Partners, []),
                    {ok, {Quality, RoleId, Gid, Name, Lev, FaceId, Power, GuildName, FormationType, FormationLev, PushList}};
                _ ->
                    {false, ?T("获取对方数据失败")}
            end;
        _ ->
            notice:alert(?T("该雇佣兽已过期")),
            time_check(Role, RoleId),
            ok
    end.
get_robot_pos_info([], _Partners, L) ->
    L;
get_robot_pos_info([#formation_pos{pos = Pos, id = Id} | FightPos], Partners, L) ->
    case lists:keyfind(Id, #partner.id, Partners) of
        #partner{bid = Bid, lev = Lev, quality = Quality, star = Star, break_lev = BreakLev} ->
            get_robot_pos_info(FightPos, Partners, [{Pos, Bid, Lev, Quality, Star, BreakLev} | L]);
        _ ->
            get_robot_pos_info(FightPos, Partners, L)
    end.

%% @doc 掠夺
-spec plunder(#role{}, role_id()) -> {false, binary()} | {ok, #role{}}.
plunder(#role{id = RoleId}, RoleId) ->
    {false, ?T("不能掠夺自己")};
plunder(Role = #role{id = RoleId, m_escort = MEscort = #m_escort{five_data = FiveDatas}, guild_bag = #guild_bag{id = Gid}}, TarRoleId = {_, TarRoleSId}) ->
    case check_can_plunder(Role) of
        {false, Msg} ->
            {false, Msg};
        {ok, PlunderCount} ->
            {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
            AttackList1 = combat_lib:gen_fight_objects(Role, FightPos),
            AttackList = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
%%            case role_robot:get_role(TarRoleId) of
            case cluster_lib:call(TarRoleSId, role_robot, get_role, [TarRoleId]) of
                {ok, #role_robot{gid = Gid}} when Gid =/= {0, <<>>} ->
                    {false, ?T("不可掠夺帮友的雇佣兽哦")};
                {ok, #role_robot{m_formation = #m_formation{all_lineups = []}}} ->
                    {false, ?T("找不到玩家数据")};
                {ok, R = #role_robot{name = TargetName, lev = TarLev, m_formation = #m_formation{use_lineup= Id, all_lineups = AllLine, list = List}}} ->
                    #formation_lineup{pos_info = PosInfo, type = BFormationType} = lists:keyfind(Id, #formation_lineup.id, AllLine),
                    {_, BFormationLev, _} = list_util:keyfind(BFormationType, 1, List, {1, 1, 0}),
                    BFightPos = formation_lib:gen_fight_pos(PosInfo, BFormationType),
                    {ok, DefListTT} = role_robot:to_fight_objects(R, [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0]),
                    case escort_mgr:cluster_check_can_combat(RoleId, TarRoleId) of
                        {ok, Quality} ->
                            Args = #{on_role_combat_end => {?MODULE, combat_over, [{plunder, TarRoleId, TarLev, Quality}]},
                                formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}],
                                ext_args => [{is_show_panel, false}, {save_replay, true}, {save_replay_other_role_ids, [TarRoleId]}],
                                target_role_name => TargetName},
                            case combat_lib:start_combat(Role, ?COMBAT_TYPE_ESCORT, AttackList, [DefListTT], Args) of
                                {ok, _Pid} ->
                                    log:save(join, {Role, ?LS("功能玩法"), ?LS("护送掠夺")}),
                                    NewFiveDats = lists:keystore(?escort_five_data_plunder_count, 1, FiveDatas, {?escort_five_data_plunder_count, PlunderCount + 1}),
                                    Role1 = Role#role{m_escort = MEscort#m_escort{five_data = NewFiveDats}},
                                    NewRole = role_trigger:fire(#evt_escort_fight{}, Role1),
                                    base_info(NewRole),
                                    {ok, NewRole};
                                {false, Msg} ->
                                    cluster_lib:cast(TarRoleSId, escort_mgr, info, [{del_combat_role, RoleId, TarRoleId}]),
%%                                    escort_mgr:info({del_combat_role, RoleId, TarRoleId}),
                                    {false, Msg}
                            end;
                        {false, Msg} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("找不到玩家数据")}
            end
    end.


to_plunder_log_data(#role{guild_bag = #guild_bag{name = GName}, m_avatar = #m_avatar{used = AvatarId}, partner_bag = #partner_bag{partner_list = Partners}, id = RoleId, name = Name, face_id = FaceId, lev = Lev, sex = Sex, power = Power, m_formation = #m_formation{use_lineup= Id, all_lineups = AllLine, list = List}},
    Award, Quality, ReplayId) ->
    #formation_lineup{pos_info = PosInfo, type = FormationType} = lists:keyfind(Id, #formation_lineup.id, AllLine),
    {_, FormationLev, _} = list_util:keyfind(FormationType, 1, List, {1, 1, 0}),
    F = fun(#formation_pos{pos = Pos, id = PId}) ->
        case lists:keyfind(PId, #partner.id, Partners) of
            #partner{bid = Bid, lev = PLev, break_lev = BreakLev, quality = Q, star = Star, power = Power1, all_attr = #attr{speed = Speed, atk = Atk, def = Def, hp_max = HpMax}} ->
                {true, #escort_pos_info{pos = Pos, id = PId, bid = Bid, lev = PLev, break_lev = BreakLev, quality = Q, star = Star, power = Power1, speed = Speed, atk = Atk, def = Def, hp = HpMax}};
            _ -> false
        end
        end,
    PList = lists:filtermap(F, PosInfo),
    #escort_plunder_log{
        quality = Quality
        ,rid = RoleId
        ,name = Name
        ,guild_name = GName
        ,face = FaceId
        ,lev = Lev
        ,sex = Sex
        ,power = Power
        ,avatar_id = AvatarId
        ,ret = 2
        ,items = Award
        ,time = date:unixtime()
        ,formation_type = FormationType
        ,formation_lev = FormationLev
        ,pos_info = PList
        ,replay_id = ReplayId
    }.

to_plunder_log_data(#role{name = Name, guild_bag = #guild_bag{name = GguildName}}, RobotId = {_, RobotSId}, Award, Result, Quality, ReplayId) ->
%%    case role_robot:get_role(RobotId) of
    case cluster_lib:call(RobotSId, role_robot, get_role, [RobotId]) of
        {ok, #role_robot{name = TargetName, gid = Gid, gname = GName, sex = Sex, power = Power, avatar_bid = AvatarId, lev = TarLev, face_id = FaceId}} ->
            case Quality >= ?quality_purple of
                true ->
                    GuildName = case GguildName of
                                    <<>> -> {string, {red, ?T("暂无公会")}};
                                    _ -> {string, {red, GguildName}}
                                end,
                    EscortName = escort_data:get_name(Quality),
                    NoticeMsg = color:msg(?T("大事不好啦！帮友~ts在“萌兽夺宝”中的~ts被玩家[~ts]~ts残忍掠夺！"),
                        [color:format({name, RobotId, TargetName}), color:format({string, {Quality, EscortName}}), color:format(GuildName), color:format({string, {red, Name}})]),
                    notice:broadcast(guild, Gid, sys_guild, NoticeMsg);
                _ ->
                    ok
            end,
            #escort_plunder_log{
                quality = Quality
                ,rid = RobotId
                ,name = TargetName
                ,guild_name = GName
                ,face = FaceId
                ,lev = TarLev
                ,sex = Sex
                ,power = Power
                ,avatar_id = AvatarId
                ,ret = Result
                ,items = Award
                ,time = date:unixtime()
                ,replay_id = ReplayId
            };
        _ ->
            #escort_plunder_log{
                quality = Quality
                ,rid = RobotId
                ,ret = Result
                ,items = Award
                ,time = date:unixtime()
                ,replay_id = ReplayId
            }
    end.

%% @doc 掠夺结算
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}} | ok.
combat_over(Role = #role{id = Id, guild_bag = #guild_bag{name = GName}, name = Name}, #combat_result{replay_id = ReplayId, replay_info = ReplayInfo, result = ?COMBAT_RESULT_WIN}, _Combat, {plunder, TarRoleId = {_, TarRoleSId}, TarLev, Quality}) ->
    Award = escort_data:get_plunder_award({Quality, TarLev}),
    GainAward = case is_double() of
                    {true, _} -> [{ItemId, ItemNum * 2} || {ItemId, ItemNum} <- Award];
                    _ -> Award
                end,
    Gain = format:val_to_gain(GainAward, escort_plunder),
    ALogData = to_plunder_log_data(Role, TarRoleId, GainAward, ?COMBAT_RESULT_WIN, Quality, ReplayId),
    escort_log_mgr:info({add_log, Id, ALogData, #escort_plunder_role.atk_logs}),
    BReplayId = list_util:keyfind(TarRoleSId, ReplayInfo, 0),
    BLogData = to_plunder_log_data(Role, Award, Quality, BReplayId),
    cluster_lib:cast(TarRoleSId, escort_log_mgr, info, [{add_log, TarRoleId, BLogData, #escort_plunder_role.def_logs}]),
%%    escort_log_mgr:info({add_log, TarRoleId, BLogData, #escort_plunder_role.def_logs}),

    RolePid = case role_query:pid(by_id, TarRoleId) of
                  {ok, Pid} -> Pid;
                  _ -> 0
              end,
    cluster_lib:cast(TarRoleSId, escort_mgr, info, [{combat_win, Id, TarRoleId, RolePid}]),
%%    escort_mgr:info({combat_win, Id, TarRoleId, RolePid}),
    {ok, Role2} = time_check(Role, TarRoleId),
    notice:alert(TarRoleId, util:fbin(?T("~ts掠夺了你的雇佣兽！"), [color:format({name, Id, Name})])),

    EscortNameT = escort_data:get_name(Quality),
    EscortName = case Quality == ?quality_orange of
                     true -> {string, {orange_2, EscortNameT}};
                     _ -> {string, {Quality, EscortNameT}}
                 end,
    GuildName = case GName of
                    <<>> -> {string, {red, ?T("暂无公会")}};
                    _ -> {string, {red, GName}}
                end,
    Content =
        case Quality >= ?quality_orange of
            true ->
                color:msg(?T("尊敬的冒险者，你在“萌兽夺宝”雇佣的~ts被[~ts]~ts残忍掠夺（橙品雇佣兽保护因此无损失）,复仇成功可获1.5倍损失奖励！"),
                        [EscortName, GuildName, {string, {red, Name}}]);
            _ ->
                color:msg(?T("尊敬的冒险者，你在“萌兽夺宝”雇佣的~ts被[~ts]~ts残忍掠夺，损失了~ts, 可通过复仇或请求同盟帮友支援挽回损失，复仇成功可获1.5倍损失奖励，加油！"),
                    [EscortName, GuildName, {string, {red, Name}}, {item_order, Award}])
                end,
    Mail = {?T("“萌兽夺宝”被掠夺通知"), Content, [], [], "“萌兽夺宝”被掠夺通知"},
    mail:send(TarRoleId, Mail),

    case role_gain:do(Role2, Gain) of
        {ok, NRole} ->
            log:log_gain(Gain, Role2, NRole, ?log_escort, util:fbin("掠夺 目标品质:~w  目标等级:~w 目标id:~w", [Quality, TarLev, TarRoleId])),
            sys_conn:pack_send(24012, {1, GainAward}),
            {ok, NRole};
        _ ->
            sys_conn:pack_send(24012, {1, GainAward}),
            ok
    end;
combat_over(#role{id = Id}, _CombatResult, _Combat, {plunder, TarRoleId = {_, TarRoleSId}, _TarLev, _Quality}) ->
%%    ALogData = to_plunder_log_data(TarRoleId, [], ?COMBAT_RESULT_LOSE, Quality),
%%    escort_log_mgr:info({add_log, Id, ALogData, #escort_plunder_role.atk_logs}),
    sys_conn:pack_send(24012, {2, []}),
    cluster_lib:cast(TarRoleSId, escort_mgr, info, [{del_combat_role, Id, TarRoleId}]),
%%    escort_mgr:info({del_combat_role, Id, TarRoleId}),
    ok;

combat_over(Role = #role{id = Id, name = Name, pid = RolePid}, #combat_result{result = ?COMBAT_RESULT_WIN}, _Combat, {atk_back, Id, LogId, Items, Name2, RobotId}) ->
    escort_log_mgr:info({atk_back_win, Id, LogId, RolePid}),
    Ridio = escort_data:const(revenge_reward),

    Msg = color:msg(?T("君子报仇十年未晚，~ts玩家在萌兽夺宝中成功向~ts玩家复仇！"), [{name, Id, Name}, {name, RobotId, Name2}]),
    notice:broadcast(rumor, Msg),

    Award = [{ItemId, util:floor(ItemNum * Ridio * 0.001)} || {ItemId, ItemNum} <- Items],

    GainAward = case is_double() of
                    {true, _} -> [{ItemId, ItemNum * 2} || {ItemId, ItemNum} <- Award];
                    _ -> Award
                end,
    Gain = format:val_to_gain(GainAward, atk_back),
    case role_gain:do(Role, Gain) of
        {ok, NRole} ->
            log:log_gain(Gain, Role, NRole, ?log_escort, util:fbin("反击 日志id:~w", [LogId])),
            sys_conn:pack_send(24012, {?COMBAT_RESULT_WIN, GainAward}),
            {ok, NRole};
        _ ->
            sys_conn:pack_send(24012, {?COMBAT_RESULT_WIN, GainAward}),
            ok
    end;
combat_over(Role = #role{id = Id, name = Name}, #combat_result{result = ?COMBAT_RESULT_WIN}, _Combat, {atk_back, TarRoleId = {_, TarRoleSId}, LogId, ItemsT, _N, _RobotId}) ->
    RolePid = case role_query:local_pid(by_id, TarRoleId) of
                  {ok, Pid} -> Pid;
                  _ -> 0
              end,
    escort_log_mgr:info({atk_back_win, TarRoleId, LogId, RolePid}),

    Items = case is_double() of
                {true, _} -> [{ItemId, ItemNum * 2} || {ItemId, ItemNum} <- ItemsT];
                    _ -> ItemsT
                end,
    MailRidio = escort_data:const(help_reward),
    MailList = [{ItemId, util:floor(ItemNum * MailRidio * 0.001)} || {ItemId, ItemNum} <- Items],
    Content = color:msg(?T("不幸中的万幸，你在”萌兽夺宝“遭遇的掠夺者已被~ts玩家击退，这是击退掠夺者后留下的奖励！"), [{name, Id, Name}]),
    {MailAssets, MailItems} = format:split_assets_items(MailList),
    Mail = {?T("“萌兽夺宝”帮助奖励"), Content, MailAssets, MailItems, "“萌兽夺宝”帮助奖励"},
    mail:send(TarRoleId, Mail),

    Name2 = case cluster_lib:call(TarRoleSId, role_robot, get_role, [TarRoleId]) of
                {ok, #role_robot{name = NameT}} -> NameT;
                _ -> <<>>
            end,
    Msg = color:msg(?T("~ts在萌兽夺宝中帮助~ts击退掠夺者，挽回了损失，真是热心又强大的战士！"), [{name, Id, Name}, {name, TarRoleId, Name2}]),
    notice:broadcast(rumor, Msg),

    Ridio = escort_data:const(request_reward),
    Award = [{ItemId, util:floor(ItemNum * Ridio * 0.001)} || {ItemId, ItemNum} <- Items],
    Gain = format:val_to_gain(Award, atk_back),
    case role_gain:do(Role, Gain) of
        {ok, NRole} ->
            log:log_gain(Gain, Role, NRole, ?log_escort, util:fbin("帮助 日志id:~w", [LogId])),
            sys_conn:pack_send(24012, {?COMBAT_RESULT_WIN, Award}),
            {ok, NRole};
        _ ->
            sys_conn:pack_send(24012, {?COMBAT_RESULT_WIN, Award}),
            ok
    end;
combat_over(#role{id = Id, pid = RolePid}, _CombatResult, _Combat, {atk_back, Id, LogId, _Items, _Name, _RobotId}) ->
    escort_log_mgr:info({atk_back_loss, Id, LogId, RolePid}),
    sys_conn:pack_send(24012, {2, []}),
    ok;
combat_over(#role{}, _CombatResult, _Combat, {atk_back, TarRoleId, LogId, _Items, _Name, _RobotId}) ->
    escort_log_mgr:info({del_combat_role, TarRoleId, LogId}),
    sys_conn:pack_send(24012, {2, []}),
    ok.

check_can_plunder(Role = #role{m_escort = #m_escort{five_data = FiveDatas}}) ->
    PlunderCount = list_util:keyfind(?escort_five_data_plunder_count, FiveDatas, 0),
    case PlunderCount >= ?escort_max_plunder_time of
        true ->
            {false, ?T("掠夺次数为0，请明天再来吧！")};
        _ ->
            OpenCond = escort_data:const(open_lev),
            case role_misc:check_open_cond(OpenCond, Role) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {ok, PlunderCount}
            end
    end.

%% @doc 获取掠夺记录的阵容信息
-spec get_push_log_info(role_id(), pos_integer(), pos_integer()) -> tuple().
get_push_log_info(TarRoleid, LogId, Type) ->
    case get_log_info(TarRoleid, LogId) of
        {false, Msg} ->
            {false, Msg};
        #escort_plunder_log{quality = Quality, name = Name, avatar_id = AvatarId, lev = LevT, guild_name = GName, face = Face, power = Power, formation_type = FType, formation_lev = FLev, pos_info = PList} ->
            PushPosInfo = [{Pos, Bid, Lev, Q, Star, min(BreakLev, ?partner_max_break)}|| #escort_pos_info{pos = Pos, bid = Bid, lev = Lev, quality = Q, star = Star, break_lev = BreakLev}<- PList],
            {ok, {Quality, LogId, Type, TarRoleid, Name, LevT, Face, AvatarId, Power, GName, FType, FLev, PushPosInfo}}
    end.

get_log_info(TarRoleid, LogId) ->
    Logs = escort_log_mgr:get_log(TarRoleid, #escort_plunder_role.def_logs),
    case lists:keyfind(LogId, #escort_plunder_log.id, Logs) of
        Log = #escort_plunder_log{} ->
            Log;
        _ ->
            {false, ?T("该掠夺信息已过期")}
    end.

check_can_atk_back(Role = #role{id = TarRoleId, m_escort = #m_escort{five_data = FiveDatas}}, TarRoleId) ->
    Count = list_util:keyfind(?escort_five_data_revenge_time, FiveDatas, 0),
    case Count >= ?escort_max_revenge_time of
        true ->
            {false, ?T("复仇次数为0，请明天再来吧！")};
        _ ->
            OpenCond = escort_data:const(open_lev),
            case role_misc:check_open_cond(OpenCond, Role) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {ok, Count}
            end
    end;
check_can_atk_back(Role = #role{m_escort = #m_escort{five_data = FiveDatas}}, _TarRoleId) ->
    Count = list_util:keyfind(?escort_five_data_help_time, FiveDatas, 0),
    case Count >= ?escort_max_help_time of
        true ->
            {false, ?T("帮助次数为0，请明天再来吧！")};
        _ ->
            OpenCond = escort_data:const(open_lev),
            case role_misc:check_open_cond(OpenCond, Role) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {ok, Count}
            end
    end.

%% @doc 反击
-spec atk_back(#role{}, role_id(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
atk_back(Role = #role{id = RoleId, m_escort = MEscort = #m_escort{five_data = FiveDatas}}, TarRoleId, LogId) ->
    case check_can_atk_back(Role, TarRoleId) of
        {ok, Count} ->
            case catch escort_log_mgr:call({can_atk_back, RoleId, TarRoleId, LogId}) of
                {ok, #escort_plunder_log{rid = RoleId}} ->
                    escort_log_mgr:info({del_combat_role, TarRoleId, LogId}),
                    {false, ?T("不能打自己")};
                {ok, #escort_plunder_log{rid = RobotId = {_, RobotSId}, items = Items, name = Name, pos_info = PosInfo, formation_type = BFormationType, formation_lev = BFormationLev}} ->
                    case cluster_lib:call(RobotSId, role_robot, get_role, [RobotId]) of
                        {ok, Robot} ->
                            {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
                            AttackList1 = combat_lib:gen_fight_objects(Role, FightPos),
                            AttackList = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
                            DefGroup =  [gen_fight_object_(P, BFormationType, Robot, Role) || P <- PosInfo],
                            Args = #{on_role_combat_end => {?MODULE, combat_over, [{atk_back, TarRoleId, LogId, Items, Name, RobotId}]}, ext_args => [{is_show_panel, false}], formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], target_role_name => Name},
                            case combat_lib:start_combat(Role, ?COMBAT_TYPE_ESCORT, AttackList, [DefGroup], Args) of
                                {ok, _Pid} ->
                                    log:save(join, {Role, ?LS("功能玩法"), ?LS("护送掠夺反击")}),
                                    NewFiveDatas = case RoleId == TarRoleId of
                                                       true ->
                                                           lists:keystore(?escort_five_data_revenge_time, 1, FiveDatas, {?escort_five_data_revenge_time, Count + 1});
                                                       _ ->
                                                           lists:keystore(?escort_five_data_help_time, 1, FiveDatas, {?escort_five_data_help_time, Count + 1})
                                                   end,
                                    NewRole = Role#role{id = RoleId, m_escort = MEscort#m_escort{five_data = NewFiveDatas}},
                                    base_info(NewRole),
                                    {ok, NewRole};
                                {false, Msg} ->
                                    escort_log_mgr:info({del_combat_role, TarRoleId, LogId}),
                                    {false, Msg}
                            end;
                        _ ->
                            escort_log_mgr:info({del_combat_role, TarRoleId, LogId}),
                            {false, ?T("找不到该玩家数据")}
                    end;
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("请求超时")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
gen_fight_object_(#escort_pos_info{pos = Pos, id = PId, bid = Bid, lev = Lev, star = Star, quality = Quality, speed = Speed, atk = Atk, def = Def, hp = Hp, break_lev = BreakLevT}, FormationType, #role_robot{id = RoleId, partners = Partners, name = Name}, Role) ->
    BreakLev = min(BreakLevT, ?partner_max_break),
    P = #partner{all_attr = AllAttr} =
        case lists:keyfind(PId, #partner.id, Partners) of
            P0 = #partner{} -> P0;
            _ ->
                ?INFO("玩家[~ts]伙伴已不存在:~w", [Name, Bid]),
                BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                P0 = partner:init_partner(Role, BaseData, PId),
                partner_lib:calc_attr(Role, P0#partner{lev = Lev, star = Star, quality = Quality, break_lev = BreakLev})
        end,
    P1 = P#partner{all_attr = AllAttr#attr{speed = Speed, atk = Atk, def = Def, hp = Hp, hp_max = Hp}, lev = Lev, star = Star, quality = Quality, break_lev = BreakLev},
    FO1 = partner_lib:gen_fight_object(RoleId, 0, P1, combat_lib:is_leader(Pos), RoleId, ?true),
    #formation_data{pos = FightPosList} = formation_data:get_formation(FormationType),
    FightPos = list_util:keyfind(Pos, FightPosList),
    FO1#fight_object{pos = FightPos}.

%% @doc 反击求助
-spec atk_back_help(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
atk_back_help(#role{guild_bag = #guild_bag{id = {0, <<>>}}}, _LogId) ->
    {false, ?T("未加入公会不可发送求助哦！")};
atk_back_help(Role = #role{id = {Rid, Sid}, pid = RolePid, name = Name, m_escort = MEscort = #m_escort{five_data = FiveDatas}}, LogId) ->
    Now = date:unixtime(),
    HelpCount = list_util:keyfind(?escort_five_data_request_time, FiveDatas, 0),
    case HelpCount >= ?escort_max_request_time of
        true ->
            {false, ?T("今日求助次数已用完")};
        _ ->
            case get_log_info({Rid, Sid}, LogId) of
                {false, Msg} ->
                    {false, Msg};
                #escort_plunder_log{atk_ret = 0, help_time = HelpTime} when Now < HelpTime ->
                    {false, ?T("求助冷却时间未结束")};
                #escort_plunder_log{atk_ret = 1} ->
                    {false, ?T("已成功复仇, 无需求助")};
                #escort_plunder_log{help_time = HelpTime} when Now >= HelpTime ->
                    NoticeMsg2 = color:msg(?T("帮友~ts在萌兽夺宝玩法中遭到掠夺，现向大家请求帮助击败掠夺者，击败后可获得奖励！~ts"), [{name, {Rid, Sid}, Name}, {href, {?click_type_escort_help, green, [Rid, Sid, LogId], ?T("【我要帮助他】")}}]),
                    case say:speak(Role, #{from => sys, channel => ?say_channel_guild, len => 0, msg => NoticeMsg2}) of
                        {false, Msg1} -> {false, Msg1};
                        {false, Msg2, _} -> {false, Msg2};
                        _ ->
                            NewFiveDatas = lists:keystore(?escort_five_data_request_time, 1, FiveDatas, {?escort_five_data_request_time, HelpCount + 1}),
                            NewRole = Role#role{m_escort = MEscort#m_escort{five_data = NewFiveDatas}},
                            base_info(NewRole),
                            escort_log_mgr:info({do_help, {Rid, Sid}, LogId, RolePid}),
                            {ok, NewRole}
                    end
            end
    end.

%% @doc 更新日志信息
-spec ref_log(#role{}, pos_integer()) -> ok.
ref_log(#role{id = Id}, LogId) ->
    case get_log_info(Id, LogId) of
        Log = #escort_plunder_log{} ->
            sys_conn:pack_send(24018, {Log}),
            ok;
        _ -> ok
    end.
