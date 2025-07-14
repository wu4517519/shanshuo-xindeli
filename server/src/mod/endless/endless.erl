%%----------------------------------------------------
%% 无尽试炼
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(endless).
-export([
    login/1
    ,ready/1
    ,init/0
    ,zero_flush/1
    ,start_combat/5
    ,is_combat_end/2
    ,combat_over/4
    ,push_ext_reward/2
    ,get_ext_reward/3
    ,push_base_info/1
    ,async_role/4
    ,push_combat_info/2
    ,push_combat_info/3
    ,check_need_select_buff/2
    ,push_select_buff_list/1
    ,push_select_buff_list/4
    ,select/2
    ,select_apply/4
    ,gm/2
    ,push/2
    ,get_type/0
    ,get_new_end_less/2
    ,gm_reset/1
    ,push/3
    ,push_combat_info/1
    ,get_type/3
    ,gm_type/2
    ,gm_rank/3
]).
-include("common.hrl").
-include("role.hrl").
-include("endless.hrl").
-include("combat.hrl").
-include("unit.hrl").
-include("formation.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("partner.hrl").
-include("rank.hrl").
-include("link.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("personal_push.hrl").

%%gm排行榜奖励
gm_rank(#role{id = Id}, Type, Idx) ->
    case endless_data:rank_reward({Type, Idx}) of
        Cfg when is_list(Cfg)->
            mail:send(Id, {?T("排行榜结算奖励"),
                color:msg(?T("尊敬的冒险者，您今日在综合试炼排行榜中获得了~ts名的的优异成绩!请查收！"),
                    [{green, Idx}]), items, Cfg, ?mail_remark_endless});
        Undef ->
            ?ERR("未知的无尽排行奖励id:~w, Idx:~w, Undef:~w， type:~w", [Id, Idx, Undef, Type]),
            ok
    end.

%% gm命令
gm_type(Role = #role{m_endless = MEndless = #m_endless{new_endless_list = NewEndLessList}}, Type) ->
    NewEndLessList1 = get_new_end_less(Type, NewEndLessList),
    NRole = Role#role{m_endless = MEndless#m_endless{type = 0, select_type = Type, new_endless_list = NewEndLessList1}},
    push_base_info(NRole),
    {ok, NRole}.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
%%登录时修复版本转换当天打了老版无尽 type
login(Role = #role{m_endless = EndLess = #m_endless{type = Type, day_pass = DayPass, flag = Flag}}) ->
    NewEndLess =
        case Flag of
            ?false ->
                case Type =:= 0 andalso DayPass > 0 of
                    true ->
                        EndLess#m_endless{day_pass = 0, day_reward = []};
                    _ ->
                        EndLess
                end;
            _ ->
                EndLess
        end,
    NewEndLess1 = NewEndLess#m_endless{flag = ?true},
    NewRole = Role#role{m_endless = NewEndLess1},
    {ok, NewRole}.

%% @doc 上线处理
ready(Role) ->
    case combat_lib:combat_pid(Role, ?COMBAT_TYPE_ENDLESS) of
        {_, ComPid} when is_pid(ComPid) ->
            push_select_buff_list(Role),
            ok;
        _ ->
            ok
    end.

%% @doc 初始化
-spec init() -> #m_endless{}.
init() ->
    SelectType = get_type(),
    NewEndLessList1 = get_new_end_less(SelectType, []),
    #m_endless{select_type = SelectType, new_endless_list = NewEndLessList1}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_endless = MEndless = #m_endless{max_id = MaxId, new_endless_list = NewEndLessList}}) ->
    SelectType = get_type(),
    NewEndLessList1 = get_new_end_less(SelectType, NewEndLessList),
    BeginId = calc_begin_round(MaxId),
    NRole = Role#role{m_endless = MEndless#m_endless{day_begin = BeginId, day_pass = 0, day_reward = [], appoint = [],
        type = 0, select_type = SelectType, new_endless_list = NewEndLessList1}},
    push_base_info(NRole),
    endless_employ:push_self_employ(NRole),
    NewMaxIdLimit = ?endless_new_limit,
    case MaxId >= NewMaxIdLimit of
        true ->
            log:save(join, {NRole, ?LS("新版无尽"), ?LS("新版无尽可参与玩家")});
        _ ->
            skip
    end,
    {ok, NRole}.

%% @doc 战斗发起
-spec start_combat(#role{}, pos_integer(), pos_integer(), list(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
start_combat(Role = #role{id = RoleId, m_endless = MEndless = #m_endless{day_reward = DayReward, type = RoleType}},
    Type, FormationType, PosInfo, HallowsId) ->
    case check_can_combat([lev, formation, gen_fight, type, unit, total_wave], Role, #{formation => FormationType, pos_info => PosInfo, type => Type}) of
        {false, Reason} ->
            {false, Reason};
        {AtkGroup0, FormationLev, PBids, UnitId, TotalWave, BeginId} ->
            case gen_monster_object(BeginId, Type) of
                {false, Reason} ->
                    {false, Reason};
                {DefendList, BFormationType, BFormationLev, TarName} ->
                    Now = date:unixtime(),
                    SysFormationType = get_sys_information_type(Type),
                    Args = #{
                        on_role_combat_end => {?MODULE, combat_over, [{BeginId, DayReward, PBids, Type, Now}]}
                        ,ext_args => [{cli_ext_args, [UnitId]}, {is_show_panel, false}, {begin_round, {BeginId, DayReward, Type}}]
                        ,formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                        ,target_role_name => TarName
                        ,is_combat_end => {?MODULE, is_combat_end, [{BeginId, Type}]}
                        ,total_wave => TotalWave
                        ,select_buff_callback => {?MODULE, check_need_select_buff, [BeginId]}
                    },
                    DunAttrs = dungeon:buff_attr(Role),
                    AtkGroup1 = [combat_lib:add_base_attr(FO, DunAttrs) || FO <- AtkGroup0],
                    AtkGroup = sprite_tree:gen_fight_object_type(Role, SysFormationType) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup1,
                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_ENDLESS, AtkGroup, [DefendList], Args) of
                        {ok, _CombatPid} ->
                            PosInfo0 = [ {Pos, PId} || {Pos, OwnId, OwnSrvId, PId} <- PosInfo, {OwnId, OwnSrvId} =:= RoleId],
                            NewType =
                                case  RoleType =:= 0 of
                                    true ->
                                        Type;
                                    _ ->
                                        RoleType
                                end,
                            Role1 = Role#role{m_endless = MEndless#m_endless{r_id = BeginId, type = NewType}},
                            {ok, NRole} = case formation:set_sys_formation(Role1, SysFormationType, FormationType, PosInfo0, HallowsId) of
                                              {ok, Role2} ->
                                                  {ok, Role2};
                                              _ ->
                                                  {ok, Role1}
                                          end,
                            holiday_return_new:send_return(NRole, {RoleId, PosInfo}, endless),      %% 回归活动任务奖励
                            NewRole = send_friend_point(PosInfo, NRole),
                            {ok, NewRole};
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("无法发起无尽试炼战斗")}
                    end
            end
    end.

%% @doc 是否战斗结束
-spec is_combat_end(#combat{}, tuple()) -> {true, atom()} | {false, atom(), pos_integer(), list(), tuple(), string()}.
is_combat_end(#combat{combat_roles = [#combat_role{pid = Pid}], total_wave = TotalWave, wave = CurrentWave}, {BeginId, Type}) ->
    ?DEBUG("is combat end ~w ~w",[BeginId, Type]),
    case combat_util:is_current_wave_action_end() of
        {true, a_win} ->
            ?DEBUG("is combat end ~w, ~w,~w, ~w",[BeginId, CurrentWave, TotalWave, Type]),
            case CurrentWave >= TotalWave of
                true -> {true, a_win};
                false ->
                    NewMaxPass = ?endless_new_max_pass,
                    case Type =/= ?endless_type_old of
                        true when CurrentWave >= NewMaxPass ->
                            notice:alert({role_pid, Pid}, ?T("已达到今日通关上限")),
                            {true, a_win};
                        _ ->
                            Round = BeginId + CurrentWave,
                            case gen_monster_object(Round, Type) of
                                {false, Msg} ->
                                    ?ERR("无尽试炼类型~w第~w关怪物数据出错 ~w", [Type, Round, Msg]),
                                    {true, a_win};
                                {DefendList, BFormationType, BFormationLev, TarName} ->
                                    NewWave = CurrentWave + 1,
                                    pass_round_buff(),
                                    role:apply(async, Pid, {fun async_role/4, [BeginId, Type, CurrentWave]}),
                                    {false, next_wave, NewWave, DefendList, {BFormationType, BFormationLev}, TarName}
                            end
                    end
            end;
        Other -> Other
    end.

%% @doc 战斗结束
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}} | ok .
combat_over(Role, #combat_result{wave_num = CurrentWave, hurt_statistics = HurtStatistics}, Combat = #combat{target_role_name = TargetName},
    {BeginId, DayReward, PBids, Type, StartCombatTime}) ->
    PassId = BeginId + CurrentWave - 1,
    %%计算奖励
    {DayItems, NewDayReward, _, _} = calc_day_reward(BeginId, PassId, DayReward, Type),
    %%战斗结束同步最大通关和今日已通关
    {Role1, NewMaxId} = set_endless(Role, Type, PassId, CurrentWave, NewDayReward, StartCombatTime),
    %%奖励
    LogType = get_log_type(Type),
    {ok, Role2, _} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, DayItems, LogType,
        util:fbin("挑战无尽试炼奖励类型~w:从~w至~w，使用英雄：~w", [Type, BeginId, PassId, PBids])),
    NRole = fire_trigger(Type, NewMaxId, Role2),
    combat_over_rank(NRole, Type),
    push_base_info(NRole),
    push_ext_reward(NRole, Type),
    endless_employ:push_self_employ(NRole),
    log_join(NRole, Type),
    case DayItems of
        [] ->
            sys_conn:pack_send(20006, {?COMBAT_RESULT_WIN, [], ?false, 0, 0, ?COMBAT_TYPE_ENDLESS, TargetName, HurtStatistics, 0, 0, []});
        _ ->
            sys_conn:pack_send(20006, {?COMBAT_RESULT_WIN, combat_end:gen_cli_items(world_lev:recalc_list_exp(Role, DayItems), []), ?true, 0, 0, ?COMBAT_TYPE_ENDLESS, TargetName, HurtStatistics, 0, 0, []})
    end,
    {ok, NRole};
combat_over(Role = #role{m_endless = #m_endless{type = RoleType}}, #combat_result{}, _Combat, {_BeginId, _DayReward, _PBids, Type, _StartCombatTime}) ->
    ?ERR("新无尽战斗结束失败玩家:~ts id:~w, 类型~w, 自己选择类型~w", [Role#role.name, Role#role.id, Type, RoleType]),
    ok;
combat_over(_Role, _CombatResult, _Combat, _Args) ->
    ok.

%% @doc 推送通关额外奖励
-spec push_ext_reward(#role{}, pos_integer()) -> ok.
push_ext_reward(Role = #role{m_endless = #m_endless{max_id = MaxId, ext_reward = ExtReward, new_endless_list = NewEndLess}}, Type) ->
    Data =
    case Type of
        ?endless_type_old ->
            ExtRewardDataList = [DataId || {DataId, DataType} <- endless_data:list_ext_reward(), DataType =:= Type],
            case lists:sort(ExtRewardDataList -- ExtReward) of
                [Id | _] ->
                    #{limit_id := LimitId} = endless_data:ext_reward({Id, Type}),
                    {Id, util:if_true(MaxId >= LimitId, ?true, ?false), MaxId, ExtReward, Type};
                _ ->
                    {0, 0, MaxId, ExtReward, Type}
            end;
        _ ->
            case lists:keyfind(Type, #new_endless.type, NewEndLess) of
                #new_endless{max_id = NewMaxId, ext_reward = NewExtReward} ->
                    ExtRewardDataList = [DataId || {DataId, DataType} <- endless_data:list_ext_reward(), DataType =:= Type],
                    case lists:sort(ExtRewardDataList -- NewExtReward) of
                        [Id | _] ->
                            #{limit_id := LimitId} = endless_data:ext_reward({Id, Type}),
                            {Id, util:if_true(NewMaxId >= LimitId, ?true, ?false), NewMaxId, NewExtReward, Type};
                        _ ->
                            {0, 0, NewMaxId, NewExtReward, Type}
                    end;
                _ ->
                    ?ERR("新无尽类型获得失败玩家:~ts id:~w, 类型~w, 自己可选择列表~w", [Role#role.name, Role#role.id, Type, NewEndLess]),
                    {0, 0, 0, [], Type}
            end
    end,
    sys_conn:pack_send(23903, Data),
    ok.

%% @doc 领取通关额外奖励
-spec get_ext_reward(#role{}, Id::pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_ext_reward(Role = #role{m_endless = MEndLess = #m_endless{max_id = MaxId, ext_reward = ExtReward}}, Id, Type = ?endless_type_old) ->
    case endless_data:ext_reward({Id, Type}) of
        #{limit_id := LimitId} when LimitId > MaxId ->
            {false, ?T("通关条件未达成")};
        #{items := Items, limit_id := LimitId} ->
            case lists:member(Id, ExtReward) of
                true ->
                    {false, ?T("奖励已领取")};
                false ->
                    GL = format:val_to_gain(Items, endless),
                    case role_gain:do_notice(Role, GL) of
                        {ok, Role1} ->
                            NRole = Role1#role{m_endless = MEndLess#m_endless{ext_reward = [Id | ExtReward]}},
                            NRole1 = gift_trigger:fire(NRole, endless_pass_every, [{?endless_first_win_max_id, LimitId}]),
                            log:log_gain(GL, Role, NRole1, ?log_endless, util:fbin("无尽试炼类型~w额外奖励id:~w", [Type, Id])),
                            push_ext_reward(NRole1, Type),
                            {ok, NRole1};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end
            end;
        _ ->
            {false, ?T("奖励不存在")}
    end;
get_ext_reward(Role = #role{m_endless = MEndLess = #m_endless{new_endless_list = NewEndList}}, Id, Type) ->
    case lists:keyfind(Type, #new_endless.type, NewEndList) of
        NewEndLess = #new_endless{max_id = MaxId, ext_reward = ExtReward} ->
            case endless_data:ext_reward({Id, Type}) of
                #{limit_id := LimitId} when LimitId > MaxId ->
                    {false, ?T("通关条件未达成")};
                #{items := Items} ->
                    case lists:member(Id, ExtReward) of
                        true ->
                            {false, ?T("奖励已领取")};
                        false ->
                            GL = format:val_to_gain(Items, endless),
                            case role_gain:do_notice(Role, GL) of
                                {ok, Role1} ->
                                    NewNewEndLess = NewEndLess#new_endless{ext_reward = [Id | ExtReward]},
                                    NewNewEndList = lists:keyreplace(Type, #new_endless.type, NewEndList, NewNewEndLess),
                                    NewMEndLess = MEndLess#m_endless{new_endless_list = NewNewEndList},
                                    NRole = Role1#role{m_endless = NewMEndLess},
                                    log:log_gain(GL, Role, NRole, ?log_endless, util:fbin("无尽试炼类型~w额外奖励id:~w", [Type, Id])),
                                    push_ext_reward(NRole, Type),
                                    {ok, NRole};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg}
                            end
                    end;
                _ ->
                    {false, ?T("奖励不存在")}
            end;
        _ ->
            {false, ?T("没有该类型的数据")}
    end.


%% @doc 推送基础信息
-spec push_base_info(#role{}) -> ok.
push_base_info(Role = #role{id = Rid, m_endless = #m_endless{day_begin = BeginId, max_id = MaxId, day_pass = DayPass,
    employ = EmployL, day_reward = DayReward, type = Type, select_type = SelectType, new_endless_list = NewEndlessList}}) ->
    %%得到老无尽排行榜信息
    {MyIdx, RankL} = rank_info(?rank_endless_round, Role),
    %%得到下一期类型和时间
    {NextType, NextLastTime} = get_next_type(),
    %%得到新无尽的排行榜信息
    NewRankType = get_new_end_less_rank_type(SelectType),
    {MyNewIdx, NewRankL} = rank_info(NewRankType, Role),
    %%得到新无尽信息
    {NewMaxId1, NewBeginId1, NewDayPass1} =
        case lists:keyfind(SelectType, #new_endless.type, NewEndlessList) of
            #new_endless{max_id = NewMaxId, day_begin = NewBeginId, day_pass = NewDayPass} ->
                {NewMaxId, NewBeginId, NewDayPass};
            _ ->
                ?ERR("新无尽类型获得失败玩家:~ts id:~w, 可选类型~w, 自己可选择列表~w", [Role#role.name, Rid, SelectType, NewEndlessList]),
                {0, 0, 0}
        end,
    %%雇佣信息
    IsEmploy = util:if_true( (length(EmployL) =:= 0) , ?false, ?true),
    CliEmployL = [{Id, Bid, PLev, Star, Quality, Power, Ext} || { {{_Rid, _SrvId}, Id}, _Name, Bid, PLev, Star, Quality, _BreakLev, Power, Ext} <- EmployL],
    IsAppoint = case endless_employ:r_list(Rid) of
                    [] ->
                        ?false;
                    _ ->
                        ?true
                end,
    IsReward = util:if_true(length(DayReward) >= ?endless_day_reward, ?true, ?false),

    sys_conn:pack_send(23900, {Type, SelectType, NextType, NextLastTime,
        MaxId, BeginId, DayPass, MyIdx, RankL, NewMaxId1, NewBeginId1, NewDayPass1, MyNewIdx, NewRankL,
        IsEmploy, CliEmployL, IsAppoint, IsReward}),
    ok.

%% @doc 回合结束同步下信息
-spec async_role(#role{}, pos_integer(), pos_integer(), pos_integer()) ->{ok, #role{}}.
async_role(Role = #role{name = Name, id = Id, m_endless = MEndless}, BeginId, Type, PassNum) ->
    %%当前的通关
    CurrentRound = BeginId + PassNum - 1,
    %%下一轮的关数
    NextRound = BeginId + PassNum,
    {NewMaxId, NewMEndless} = set_new_max_id(MEndless, Type, CurrentRound, Name, Id),
    NewMEndless1 = NewMEndless#m_endless{r_id = NextRound},
    Role1 = Role#role{m_endless = NewMEndless1},
    NRole = fire_trigger(Type, NewMaxId, Role1),
    push_combat_info(NRole, Type),
    {ok, NRole}.

%% @doc 请求23902的时候战斗跨过了0点
- spec push_combat_info(#role{}) -> ok.
push_combat_info(Role = #role{pid = Pid, m_endless = #m_endless{type = 0}}) ->
    case combat_lib:combat_pid(Role, ?COMBAT_TYPE_ENDLESS) of
        {_, ComPid} when is_pid(ComPid) ->
            combat:send_info(ComPid, ?MODULE, get_type, [{Pid}]);
        _ ->
            ok
    end,
    ok;
push_combat_info(Role = #role{m_endless = #m_endless{type = Type}}) ->
    push_combat_info(Role, Type).

%% @doc 推送战斗新无尽的类型
-spec get_type(_, #combat{}, tuple()) -> ok.
get_type(_, #combat{ext_args = ExtArgs}, {Pid}) ->
    case lists:keyfind(begin_round, 1, ExtArgs) of
        {begin_round, {_ExtBeginId, _ExtDayReward, ExtType}} ->
            role:apply(async, Pid, {fun push_combat_info/2, [ExtType]});
        _ ->
            ok
    end,
    ok.

%% @doc 推送战斗信息
-spec push_combat_info(#role{}, pos_integer()) -> ok.
push_combat_info(Role = #role{link = #link{conn_pid = ConnPid}, name = Name, id = Id,
    m_endless = #m_endless{r_id = CombatRound ,day_begin = BeginId, day_reward = DayReward, max_id = MaxId,
        ext_reward = ExtReward, new_endless_list = NewEndLessList}}, Type) ->
    case combat_lib:combat_pid(Role, ?COMBAT_TYPE_ENDLESS) of
        {_, ComPid} when is_pid(ComPid) ->
            case Type of
                ?endless_type_old ->
                    combat:send_info(ComPid, ?MODULE, push_combat_info, [{ConnPid, CombatRound, BeginId, DayReward, MaxId, ExtReward, Type}]);
                _ ->
                    case lists:keyfind(Type, #new_endless.type, NewEndLessList) of
                        #new_endless{day_begin = NewBeginId, max_id = NewMaxId, ext_reward = NewExtReward} ->
                            combat:send_info(ComPid, ?MODULE, push_combat_info, [{ConnPid, CombatRound, NewBeginId, DayReward, NewMaxId, NewExtReward, Type}]);
                        _ ->
                            ?ERR("玩家~ts id~w无尽回合结束推送读取失败type~w,无尽列表~w", [Name, Id, Type, NewEndLessList]),
                            ok
                    end
            end,
            ok;
        _ ->
            ok
    end.

%% @doc 推送战斗信息
-spec push_combat_info(_, #combat{}, tuple()) -> ok.
push_combat_info(_, #combat{ext_args = ExtArgs}, {ConnPid, CombatRound, DayBegin, OldDayReward, MaxId, ExtReward, Type}) ->
    {BeginId, DayReward, NewType} = case lists:keyfind(begin_round, 1, ExtArgs) of
                               {begin_round, {ExtBeginId, ExtDayReward, ExtType}} ->
                                   {ExtBeginId, ExtDayReward, ExtType};
                               _ ->
                                   {DayBegin, OldDayReward, Type}
                           end,
    ExtRewardDataList = [DataId || {DataId, DataType} <- endless_data:list_ext_reward(), DataType =:= NewType],
    {ExtId, ExtStatus} = case lists:sort(ExtRewardDataList -- ExtReward) of
                             [Id | _] ->
                                 #{limit_id := LimitId} = endless_data:ext_reward({Id, NewType}),
                                 {Id, util:if_true(MaxId >= LimitId, ?true, ?false)};
                             _ ->
                                 {0, 0}
                         end,
    {AccReward, NDayReward, RestRewardRound, MaxRewardRound} = calc_day_reward(BeginId, CombatRound - 1, DayReward, NewType),
    BuffList = combat_dict:get_var(buff_rest_round, []),
    Fun = fun({BuffId, RestRound}, Acc) ->
        #{group_id := GroupId} = endless_data:get_buff(BuffId),
        [{BuffId, GroupId, RestRound} | Acc]
          end,
    NBuffList = lists:foldl(Fun, [], BuffList),
    IsRewardBuff = util:if_true(length(NDayReward) >= ?endless_day_reward, ?true, ?false),
    sys_conn:pack_send(ConnPid, 23902, {CombatRound, MaxId, NBuffList, RestRewardRound, MaxRewardRound, IsRewardBuff, AccReward, ExtId, ExtStatus, NewType}),
    ok.

%% @doc 检查时间
-spec check_need_select_buff(#combat{}, pos_integer()) -> {true, #combat{}, pos_integer()} | false.
check_need_select_buff(Combat = #combat{combat_roles = [#combat_role{conn_pid = ConnPid}], wave = Wave}, BeginId) ->
    LastWave = combat_dict:get_var(select_buff_wave, 0),
    case LastWave =:= 0 orelse Wave - LastWave >= ?endless_select_buff_round of
        true ->
            RandBuffL = rand_buff_list(),
            FightObject = combat_util:a_objects(),
            combat_dict:set_var(select_buff_list, RandBuffL),
            PList = cli_partner_status(FightObject, []),
            {FormationType, FormationLev} = combat_dict:get_formation(?COMBAT_GROUP_A),
            notice_below:send(ConnPid, endless),
            sys_conn:pack_send(ConnPid, 23910, {?true, RandBuffL, PList, FormationType, FormationLev, BeginId + Wave - 1}),
            {true, Combat, ?hour_ms(1)};
        _ ->
            false
    end.

%% @doc 推送BUFF选择列表
-spec push_select_buff_list(#role{}) -> ok.
push_select_buff_list(Role = #role{link = #link{conn_pid = ConnPid}, m_endless = #m_endless{r_id = CurrentRound}}) ->
    case combat_lib:combat_pid(Role, ?COMBAT_TYPE_ENDLESS) of
        {_, ComPid} when is_pid(ComPid) ->
            combat:send_info(ComPid, ?MODULE, push_select_buff_list, [ConnPid, CurrentRound]),
            ok;
        _ ->
            ok
    end.

%% @doc 推送BUFF选择列表
-spec push_select_buff_list(atom(), #combat{}, pid(), pos()) -> ok.
push_select_buff_list(in_select_buff, #combat{}, ConnPid, CurrentRound) ->
    case combat_dict:get_var(select_buff_list, []) of
        SelectBuffList = [_ | _] ->
            FightObject = combat_util:a_objects(),
            PList = cli_partner_status(FightObject, []),
            {FormationType, FormationLev} = combat_dict:get_formation(?COMBAT_GROUP_A),
            notice_below:send(ConnPid, endless),
            sys_conn:pack_send(ConnPid, 23910, {?true, SelectBuffList, PList, FormationType, FormationLev, CurrentRound}),
            ok;
        _ ->
            ok
    end;
push_select_buff_list(_StateName, _Combat, _ConnPid, _) ->
    ok.

%% @doc 选择BUFF
-spec select(#role{}, pos_integer()) -> ok | {false, bitstring()}.
select(Role = #role{link = #link{conn_pid = ConnPid}}, Id) ->
    case combat_lib:combat_pid(Role, ?COMBAT_TYPE_ENDLESS) of
        {_, ComPid} when is_pid(ComPid) ->
            combat:send_info(ComPid, ?MODULE, select_apply, [Id, ConnPid]),
            ok;
        _ ->
            {false, ?T("当前战斗已结束")}
    end.

%% @doc 选择BUFF
-spec select_apply(atom(), #combat{}, pos_integer(), pid()) -> ok | {atom(), atom()}.
select_apply(in_select_buff, #combat{combat_roles = [#combat_role{pid = Pid, name = Name}], wave = CurrentWave, ext_args = ExtArgs}, Id, ConnPid) ->
    case combat_dict:get_var(select_buff_list, []) of
        SBuffIds = [_ | _] ->
            BuffIds = [ B || {_, B} <- SBuffIds],
            case lists:member(Id, BuffIds) of
                false ->
                    ?ERR("玩家[~ts]选择BUFF[~w][~w]不存在", [Name, Id, SBuffIds]),
                    sys_conn:pack_send(ConnPid, 23911, {?true, ?T("Buff不存在")}),
                    ok;
                _ ->
                    #{skill_id := SkillId, round := Round} = endless_data:get_buff(Id),
                    Skill = skill_data:get_skill(SkillId),
                    Fun = fun(Pos) ->
                        NSkill = [Skill],
                        combat_dict:set_passive_skills(Pos, NSkill)
                          end,
                    lists:map(Fun, combat_dict:all_a()),
                    combat_dict:set_var(select_buff_list,[]),
                    combat_dict:set_var(select_buff_wave, CurrentWave),
                    BuffRest = combat_dict:get_var(buff_rest_round, []),
                    NewBuffRest = lists:keystore(Id, 1, BuffRest, {Id, Round}),
                    combat_dict:set_var(buff_rest_round, NewBuffRest),
                    sys_conn:pack_send(ConnPid, 23911, {?true, ?T("选择成功")}),
                    role:apply(async, Pid, {fun push_select_buff_list/1, []}),
                    case lists:keyfind(begin_round, 1, ExtArgs) of
                        {begin_round, {_, _, ExtType}} ->
                            role:apply(async, Pid, {fun push_combat_info/2, [ExtType]});
                        _ ->
                            ok
                    end,

                    case CurrentWave =:= 1 of
                        true -> role_trigger:async_fire(Pid, #evt_endless_fight{});
                        _ -> ok
                    end,
                    {next_state, in_ready}
            end;
        _Temp ->
            ?ERR("玩家[~ts]选择BUFF[~w][~w]不存在", [Name, _Temp, Id]),
            sys_conn:pack_send(ConnPid, 23911, {?true, ?T("BUFF不存在")}),
            ok
    end;
select_apply(_StateName, _Combat, _BuffId, ConnPid) ->
    sys_conn:pack_send(ConnPid, 23911, {?true, ?T("当前不是选择BUFF阶段")}),
    ok.

%% @doc gm命令接口
-spec gm(#role{}, integer()) -> {ok, #role{}}.
gm(Role = #role{m_endless = MEndless = #m_endless{max_id = MaxId}}, Id) ->
    NewMaxId = util:if_true(MaxId >= Id, MaxId, Id),
    NRole = Role#role{m_endless = MEndless#m_endless{day_begin = Id, max_id = NewMaxId}},
    push_base_info(NRole),
    {ok, NRole}.

%% @doc gm命令接口
-spec gm_reset(#role{}) -> {ok, #role{}}.
gm_reset(Role = #role{m_endless = MEndless})->
    NewMEndless = MEndless#m_endless{type = 0},
    NewRole = Role#role{m_endless = NewMEndless},
    push_base_info(NewRole),
    {ok, NewRole}.

%%推送协议
push(#role{m_endless = #m_endless{max_id = MaxId, ext_reward = ExtReward,
    new_endless_list = NewEndLessList, select_type = SelectType}}, Code = 23912) ->
    ExtRewardDataList = [DataId || {DataId, DataType} <- endless_data:list_ext_reward(), DataType =:= ?endless_type_old],
    Flag =
        case lists:sort(ExtRewardDataList -- ExtReward) of
            [Id | _] ->
                #{limit_id := LimitId} = endless_data:ext_reward({Id, ?endless_type_old}),
                case MaxId >= LimitId of
                    true ->
                        ?true;
                    _ ->
                        ?false
                end;
            _ ->
                ?false
        end,
    NewFlag =
        case Flag of
            ?false ->
                case lists:keyfind(SelectType, #new_endless.type, NewEndLessList) of
                    #new_endless{max_id = NewMaxId, ext_reward = NewExtReward} ->
                        ExtRewardDataList1 = [DataId1 || {DataId1, DataType1} <- endless_data:list_ext_reward(), DataType1 =:= SelectType],
                        case lists:sort(ExtRewardDataList1 -- NewExtReward) of
                            [Id1 | _] ->
                                #{limit_id := LimitId1} = endless_data:ext_reward({Id1, SelectType}),
                                case NewMaxId >= LimitId1 of
                                    true ->
                                        ?true;
                                    _ ->
                                        ?false
                                end;
                            _ ->
                                ?false
                        end;
                    _ ->
                        ?false
                end;
            _ ->
                ?true
        end,
    sys_conn:pack_send(Code, {NewFlag}),
    ok;
push(Role, Code) ->
    ?ERR("协议请求错误玩家~ts id~w 协议号~w",[Role#role.name, Role#role.id, Code]),
    ok.

%%推送协议
push(Role, Code = 23913, Type) ->
    NewRankType = get_new_end_less_rank_type(Type),
    {MyNewIdx, NewRankL} = rank_info(NewRankType, Role),
    sys_conn:pack_send(Code, {MyNewIdx, NewRankL}),
    ok;
push(Role, Code, Data) ->
    ?ERR("协议请求错误玩家~ts id~w 协议号~w, 数据~w",[Role#role.name, Role#role.id, Code, Data]),
    ok.

%% @doc 得到新无尽的类型
-spec get_type() -> pos_integer().
get_type() ->
    StartUnixTime = date:datetime_to_seconds(?endless_start_date),
    StartDay = date:day_diff(StartUnixTime, date:unixtime()) + 1,
    AllType = endless_data:get_all_type(),
    AllDay = lists:sum(endless_data:get_all_day()),
    NowDay =
        case StartDay rem AllDay of
            0 ->
                AllDay;
            RemDay ->
                RemDay
        end,
    Type = do_get_type(NowDay, AllType, 1, 0),
    Type.

%% @doc 给新无尽类型刷新
-spec get_new_end_less(pos_integer(), list()) -> list().
get_new_end_less(SelectType, NewEndLessList) ->
    case lists:keyfind(SelectType, #new_endless.type, NewEndLessList) of
        NewEndLess = #new_endless{max_id = MaxId} ->
            BeginId = calc_begin_round(MaxId),
            NewEndLess1 = NewEndLess#new_endless{day_begin = BeginId, day_pass = 0},
            NewEndLessList1 = lists:keyreplace(SelectType, #new_endless.type, NewEndLessList, NewEndLess1),
            NewEndLessList1;
        _ ->
            BeginId = calc_begin_round(0),
            NewEndLess = #new_endless{type = SelectType, day_begin = BeginId},
            NewEndLessList1 = [NewEndLess | NewEndLessList],
            NewEndLessList1
    end.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%% 获得战斗单位
get_fight_object([], _Role, _BuffAttrs, L, _PosInfo, PBids, _Type) ->
    {ok, L, PBids};
get_fight_object([{_, _, _, 0} | T], Role, BuffAttrs, L, PosInfo, PBids, Type)  ->
    get_fight_object(T, Role, BuffAttrs, L, PosInfo, PBids, Type);
get_fight_object([{Pos, Rid, SrvId, Id} | T], Role = #role{id = RoleId}, BuffAttrs, L, PosInfo, PBids, Type) when {Rid, SrvId} =:= RoleId ->
    case [1 || {Pos2, Rid2, SrvId2, Id2} <- T, Id2 > 0, (Pos =:= Pos2 orelse (Id =:= Id2 andalso {Rid2,SrvId2} =:= RoleId ))] of
        [] ->
            case partner_lib:get_partner(Role, Id) of
                false ->
                    get_fight_object(T, Role, BuffAttrs, L, PosInfo, PBids, Type);
                #partner{end_time = EndTime} when EndTime =/= 0 ->
                    {false, ?T("赋能英雄无法参与无尽试炼")};
                Partner = #partner{bid = Bid, camp_type = CampType} ->
                    Flag =
                        case judge_type(CampType, Type) of
                            ok ->
                                case endless_data:get_limit_partner_list(Type) of
                                    BidList when is_list(BidList) ->
                                        case lists:member(Bid, BidList) of
                                            true ->
                                                false;
                                            _ ->
                                                ok
                                        end;
                                    _ ->
                                        ok
                                end;
                            _ ->
                                false
                        end,
                    case Flag of
                        ok ->
                            case lists:member(Bid, PBids) of
                                false ->
                                    FO1 = partner_lib:gen_fight_object(Role, Partner, combat_lib:is_leader(Pos)),
                                    #partner_base_data{rare_type = Quality} = partner_data:get_base(Bid),
                                    #formation_fight_info{fight_pos = FightPos} = lists:keyfind(Pos, #formation_fight_info.pos, PosInfo),
                                    get_fight_object(T, Role, BuffAttrs, [FO1#fight_object{pos = FightPos, quality = Quality} | L], PosInfo, [Bid | PBids], Type);
                                _ ->
                                    {false, ?T("不能上阵重复英雄")}
                            end;
                        _ ->
                            {false, ?T("上阵了不符合条件的英雄")}
                    end
            end;
        _ ->
            {false, ?T("不能上阵重复英雄")}
    end;
get_fight_object([{Pos, Rid, SrvId, Id} | T], Role = #role{lev = RoleLev, id = RoleId, m_endless = #m_endless{employ = EmployL}}, BuffAttrs, L, PosInfo, PBids, Type) when {Rid, SrvId} =:= {0, <<>>} ->
    case [1 || {Pos2, Rid2, SrvId2, Id2} <- T, Id2 > 0, (Pos =:= Pos2 orelse (Id =:= Id2 andalso {Rid2,SrvId2} =:= {0,<<>>}))] of
        [] ->
            case lists:keyfind({{Rid,SrvId}, Id}, 1, EmployL) of
                false ->
                    ?ERR("~w的支援英雄 {~w, ~w} ~w 不存在了1", [RoleId, Rid, SrvId, Id]),
                    {false, ?T("支援英雄不存在")};
                {_, _RName, Bid, PLev, Star, Quality, _BreakLev, _Power, _Ext}  ->
                    #partner_base_data{camp_type = CampType} = partner_data:get_base(Bid),
                        Flag =
                            case judge_type(CampType, Type) of
                                ok ->
                                    case endless_data:get_limit_partner_list(Type) of
                                        BidList when is_list(BidList) ->
                                            case lists:member(Bid, BidList) of
                                                true ->
                                                    false;
                                                _ ->
                                                    ok
                                            end;
                                        _ ->
                                            ok
                                    end;
                                _ ->
                                    false
                            end,
                    case Flag of
                        ok ->
                            case lists:member(Bid, PBids) of
                                false ->
                                    Fun = fun(#fight_object{master_id = MasterId}) when MasterId =/= RoleId -> true;
                                        (_) -> false
                                          end,
                                    case lists:any(Fun, L) of
                                        false ->
                                            case endless_data:get_robot(Id) of
                                                #endless_robot_data{unit_id = UnitId} ->
                                                    #formation_fight_info{fight_pos = FightPos} = lists:keyfind(Pos, #formation_fight_info.pos, PosInfo),
                                                    FO =  unit_monster:to_fight_object(RoleLev, FightPos, UnitId),
                                                    FO1 = FO#fight_object{master_id = RoleId, object_id = Id, object_bid = Bid, object_type = ?FIGHT_TYPE_PARTNER, star = Star, lev = PLev, quality =  Quality},
                                                    get_fight_object(T, Role, BuffAttrs, [ FO1 | L], PosInfo, PBids, Type);
                                                _ ->
                                                    ?ERR("~w的支援英雄 {~w, ~w} ~w 不存在了2", [RoleId, Rid, SrvId, Id]),
                                                    {false, ?T("支援英雄不存在")}
                                            end;
                                        _ ->
                                            {false, ?T("每次只能上阵一个支援英雄")}
                                    end;
                                _ ->
                                    {false, ?T("不能上阵重复英雄")}
                            end;
                        _ ->
                            {false, ?T("上阵了不符合条件的英雄")}
                    end
            end;
        _ ->
            {false, ?T("不能上阵重复英雄")}
    end;
get_fight_object([{Pos, Rid, SrvId, Id} | T], Role = #role{id = RoleId, partner_bag = #partner_bag{partner_list = PartnerList},
    m_endless = #m_endless{employ = EmployL}}, BuffAttrs, L, PosInfo, PBids, Type) ->
    case [1 || {Pos2, Rid2, SrvId2, Id2} <- T, Id2 > 0, (Pos =:= Pos2 orelse {Rid,SrvId,Id} =:= {Rid2,SrvId2,Id2})] of
        [] ->
            case lists:keyfind({{Rid,SrvId}, Id}, 1, EmployL) of
                false ->
                    ?ERR("~w的支援英雄 {~w, ~w} ~w 不存在了3", [RoleId, Rid, SrvId, Id]),
                    {false, ?T("支援英雄不存在")};
                {_, RName, Bid, PLev, Star, _Quality, BreakLev, Power, Ext}  ->
                    #partner_base_data{camp_type = CampType} = partner_data:get_base(Bid),
                    Flag =
                        case judge_type(CampType, Type) of
                            ok ->
                                case endless_data:get_limit_partner_list(Type) of
                                    BidList when is_list(BidList) ->
                                        case lists:member(Bid, BidList) of
                                            true ->
                                                false;
                                            _ ->
                                                ok
                                        end;
                                    _ ->
                                        ok
                                end;
                            _ ->
                                false
                        end,
                    Flag1 =
                        case Type of
                            ?endless_type_old ->
                                Flag;
                            _ when Flag =:= false ->
                                Flag;
                            _ ->
                                case get_same_camp_partner(PartnerList, CampType) of
                                    [] ->
                                        false;
                                    NewPartnerList ->
                                        #partner{power = PowerT} = list_util:keymax(NewPartnerList, #partner.power),
                                        case Power =< PowerT * 1.2 of
                                            true ->
                                                ok;
                                            _ ->
                                                false
                                        end
                                end
                        end,
                    case Flag1 of
                        ok ->
                            case lists:member(Bid, PBids) of
                                false ->
                                    Fun = fun(#fight_object{master_id = MasterId}) when MasterId =/= RoleId -> true;
                                        (_) -> false
                                          end,
                                    case lists:any(Fun, L) of
                                        false ->
                                            Partner =
                                                case role_robot:get_partner({Rid,SrvId}, Id) of
                                                    {ok, P2 = #partner{}} -> P2;
                                                    _ ->
                                                        ?INFO("玩家[~ts]英雄已不存在:~w", [RName, Bid]),
                                                        BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                                                        P0 = partner:init_partner(Role, BaseData, Id, PLev, Star),
                                                        UseSkin = list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0),
                                                        partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev, power = Power, use_skin = UseSkin})
                                                end,
                                            FO1 = partner_lib:gen_fight_object({Rid,SrvId}, self(), Partner, combat_lib:is_leader(Pos), {Rid,SrvId}, ?false),
                                            #formation_fight_info{fight_pos = FightPos} = lists:keyfind(Pos, #formation_fight_info.pos, PosInfo),
                                            get_fight_object(T, Role, BuffAttrs, [FO1#fight_object{pos = FightPos} | L], PosInfo, PBids, Type);
                                        _ ->
                                            {false, ?T("每次只能上阵一个支援英雄")}
                                    end;
                                _ ->
                                    {false, ?T("不能上阵重复英雄")}
                            end;
                        _ ->
                            {false, ?T("上阵了不符合条件的英雄")}
                    end
            end;
        _ ->
            {false, ?T("不能上阵重复英雄")}
    end.

%% 生成当前关卡怪
gen_monster_object(Round, Type) ->
    #endless_data{lev = ULev, unit_ids = [UnitId], name = TarName, formation = EndLessFormation} = endless_data:get({Type, Round}),
    #unit_data{formation = UnitFormation} = unit_data:get(UnitId),
    {BFormationType, BFormationLev} = util:if_true(EndLessFormation =:= undefined, UnitFormation, EndLessFormation),
    case unit_monster:gen_fight_objects(ULev, UnitId, BFormationType, BFormationLev) of
        [] -> {false, ?T("怪物配置有问题")};
        [DefendList1 | _] ->
            DefendList = [ DFO#fight_object{lev = ULev} || DFO = #fight_object{} <- DefendList1 ],
            {DefendList, BFormationType, BFormationLev, TarName}
    end.

%% 检查战斗条件
check_can_combat([lev|Other], Role = #role{lev = Lev, m_endless = #m_endless{max_id = MaxId}}, Cache = #{type := Type}) ->
    OpenCond = endless_data:get_const(open_lev),
    case Type of
        ?endless_type_old ->
            case role_misc:check_open_cond(OpenCond, Role) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    check_can_combat(Other, Role, Cache)
            end;
        _ ->
            NewMaxIdLimit = ?endless_new_limit,
            NewLimitLev = ?endless_new_limit_lev,
            case MaxId >= NewMaxIdLimit of
                true ->
                    case Lev >= NewLimitLev of
                        true ->
                            check_can_combat(Other, Role, Cache);
                        _ ->
                            {false, ?T("90级后开启挑战")}
                    end;
                _ ->
                    {false, ?T("无尽试炼通关200关后开启")}
            end
    end;
check_can_combat([formation|Other], Role = #role{m_formation = #m_formation{list = List}}, Cache = #{formation := FormationType}) ->
    case lists:member(FormationType, List) of
        false ->
            {false, ?T("相关阵法不存在或未激活")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([gen_fight|Other], Role, Cache = #{formation := FormationType, pos_info := PosInfo, type := Type}) ->
    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
    FormationLev = formation_lib:get_formation_lev(Role, FormationType),
    case get_fight_object(PosInfo, Role, [], [], FightPos, [], Type) of
        {false, Msg} ->
            {false, Msg};
        {ok, [], _} ->
            {false, ?T("至少上阵一个英雄")};
        {ok, AtkGroup, PBids} ->
            check_can_combat(Other, Role, Cache#{atk_group => AtkGroup, formation_lev => FormationLev, p_bids => PBids});
        _ ->
            ?ERR("无尽试炼生成英雄失败"),
            {false, ?T("英雄生成失败")}
    end;
check_can_combat([is_employ|Other], Role = #role{id = RoleId}, Cache = #{pos_info := PosInfo}) ->
    case [1 || {_Pos, Rid, SrvId, _Id} <- PosInfo,  {Rid,SrvId} =/= RoleId ] of
        [] ->
            check_can_combat(Other, Role, Cache#{is_employ => ?false});
        _ ->
            check_can_combat(Other, Role, Cache#{is_employ => ?true})
    end;
check_can_combat([type | Other], Role = #role{m_endless = #m_endless{day_begin = BeginId, new_endless_list = NewEndLessList,
    type = RoleType, select_type = SelectType}},
    Cache = #{type := Type}) ->
    case RoleType of
        %%今日没挑战过并且选择老无尽
        0 when Type =:= ?endless_type_old ->
            check_can_combat(Other, Role, Cache#{beginId => BeginId});
        %%今日没挑战过选择新无尽
        0 ->
            case Type =:= SelectType of
                %%符合今日轮换的新无尽类型
                true ->
                    case lists:keyfind(Type, #new_endless.type, NewEndLessList) of
                        #new_endless{day_begin = NewDayBegin} ->
                            check_can_combat(Other, Role, Cache#{beginId => NewDayBegin});
                        _ ->
                            ?ERR("挑战新无尽玩家:~ts数据异常 id:~w, type:~w, 无尽列表~w", [Role#role.name, Role#role.id, Type, NewEndLessList]),
                            {false, ?T("玩家数据异常")}
                    end;
                _ ->
                    {false, ?T("当前不可挑战此类型")}
            end;
        %%今日打过老无尽 并且选择老无尽
        ?endless_type_old when Type =:= ?endless_type_old ->
            check_can_combat(Other, Role, Cache#{beginId => BeginId});
        %%今日打过老无尽 并且选择不相同的新无尽
        ?endless_type_old ->
            {false, ?T("当前不可挑战此类型")};
        %%今日打过新无尽 并且选择相同的新无尽
        Type ->
            case Type =:= SelectType of
                %%符合今日轮换的新无尽类型
                true ->
                    case lists:keyfind(Type, #new_endless.type, NewEndLessList) of
                        #new_endless{day_begin = NewDayBegin} ->
                            check_can_combat(Other, Role, Cache#{beginId => NewDayBegin});
                        _ ->
                            ?ERR("挑战新无尽玩家:~ts数据异常 id:~w, type:~w, 无尽列表~w", [Role#role.name, Role#role.id, Type, NewEndLessList]),
                            {false, ?T("玩家数据异常")}
                    end;
                _ ->
                    {false, ?T("当前不可挑战此类型")}
            end;
        %%今日打过新无尽，并且选择不相同的新无尽
        _ ->
            {false, ?T("当前不可挑战此类型")}
    end;
check_can_combat([unit |Other], Role, Cache = #{type := Type, beginId := BeginId}) ->
    case endless_data:get({Type, BeginId}) of
        #endless_data{unit_ids = [UnitId]} ->
            check_can_combat(Other, Role, Cache#{unit_id => UnitId});
        _ ->
            ?ERR("[~ts]发起了类型~w[~w]关的无尽试炼", [Role#role.name, Type, BeginId]),
            {false, ?T("无法发起无尽试炼战斗")}
    end;
check_can_combat([total_wave |Other], Role, Cache = #{type := Type, beginId := BeginId}) ->
    case Type of
        ?endless_type_old ->
            TotalWave = ?endless_max_round - BeginId + 1,
            check_can_combat(Other, Role, Cache#{total_wave => TotalWave});
        _ ->
            TotalWave = ?endless_new_max_round - BeginId + 1,
            check_can_combat(Other, Role, Cache#{total_wave => TotalWave})
    end;
check_can_combat([], _Role, #{atk_group := AtkGroup, formation_lev := FormationLev, p_bids := PBids, unit_id := UnitId,
    total_wave := TotalWave, beginId := BeginId}) ->
    {AtkGroup, FormationLev, PBids, UnitId, TotalWave, BeginId}.

%% 计算挑战开始关卡
calc_begin_round(MaxId) ->
    max(1, MaxId - ?endless_backoff_num).

%% 计算每日首通关卡数奖励
calc_day_reward(DayId, PassId, DayReward, Type) ->
    Fun = fun(Id, {Acc, DayAcc}) ->
        case Id =< 0 orelse length(DayAcc) >= ?endless_day_reward orelse lists:member(Id, DayReward) of
            true ->
                {Acc, DayAcc};
            _ ->
                R = endless_data:day_reward({Id, Type}),
                {item_lib:merge(R, Acc), [Id | DayAcc]}
        end
          end,
    {DayItems, NewDayReward} = lists:foldr(Fun, {[], DayReward}, lists:seq(DayId, PassId)),
    RestRound = util:if_true(length(NewDayReward) =< ?endless_day_reward, ?endless_day_reward - length(NewDayReward), 0),
    MaxRewardRound =
        case Type of
            ?endless_type_old ->
                min(DayId + ?endless_day_reward - 1, ?endless_max_round);
            _ ->
                min(DayId + ?endless_day_reward - 1, ?endless_new_max_round)
        end,
    RestRewardRound = max(MaxRewardRound - RestRound - PassId + 1, 0),
    {DayItems, NewDayReward, RestRewardRound, MaxRewardRound}.

%%获得排行榜信息
rank_info(0, _Role) ->
    {0, []};
rank_info(Type, Role = #role{id = Rid}) ->
    RankList = rank:list(Type),
    {ok, Acc} =
    case rank:check_rank_cond_endless(Role) of
        ok ->
            do_rank_info(Type, RankList, 3, []);
        _ ->
            {ok, []}
    end,
    MyIdx = rank:idx(Type, Rid, RankList),
    {MyIdx, Acc}.

do_rank_info(_Type, _RankList, Num, Acc) when Num =< 0->
    {ok, Acc};
do_rank_info(Type, RankList, Num, Acc) ->
    case rank:rank(Type, Num, RankList) of
        {ok, #rank_rc{name = Name, rid = FstRid, srv_id = FstSrvId, val1 = Val}} ->
            NewAcc = [{Num, Name, FstRid, FstSrvId, Val} | Acc],
            do_rank_info(Type, RankList, Num - 1, NewAcc);
        _Other ->
            do_rank_info(Type, RankList, Num - 1, Acc)
    end.

%%转换成客户端信息
cli_partner_status([], Acc) ->
    Acc;
cli_partner_status([#fight_object{object_type = ?FIGHT_TYPE_HALLOWS} | Rest], Acc) ->
    cli_partner_status(Rest, Acc);
cli_partner_status([#fight_object{object_type = ?FIGHT_TYPE_SPRITE} | Rest], Acc) ->
    cli_partner_status(Rest, Acc);
cli_partner_status([#fight_object{master_id = {RId, SrvId}, pos = Pos, object_id = PId, hp = Hp, hp_max = HpMax, object_bid = PBid, lev = Lev, star = Star, extra_data = ExtraAata} | Rest], Acc) ->
    UseSkin = list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtraAata, 0),
    ResnateLev = list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtraAata, 0),
    NAcc = [{RId, SrvId, Pos, PId, PBid, Lev, Star, 1, util:ceil(Hp * 100 / HpMax), UseSkin, ResnateLev} | Acc],
    cli_partner_status(Rest, NAcc).

%%减去Buff
pass_round_buff() ->
    BuffRest = combat_dict:get_var(buff_rest_round, []),
    Fun = fun({Id, RestRound}, Acc) ->
              case RestRound - 1 > 0 of
                  true ->
                      [{Id, RestRound - 1} | Acc];
                  _ ->
                      lists:map(fun(Pos) ->
                          #{skill_id := SkillId} = endless_data:get_buff(Id),
                          OldSkill = combat_dict:get_passive_skills(Pos),
                          NSkill = lists:keydelete(SkillId, #skill_data.bid, OldSkill),
                          combat_dict:set_passive_skills(Pos, NSkill)
                      end, combat_dict:all_a()),
                      Acc
              end
          end,
    NewBuffRest = lists:foldl(Fun, [], BuffRest),
    combat_dict:set_var(buff_rest_round, NewBuffRest),
    ok.

%%随机Buff列表
rand_buff_list() -> do_group_buff_rand([1,2,3], []).

%%随机Buff列表
do_group_buff_rand([], L) ->
    L;
do_group_buff_rand([ GroupId | Rest ], L) ->
    BuffCfgs = endless_data:buff_type(GroupId),
    NBuffCfgs = [ BuffData || BuffData = #{condition := Cond} <- BuffCfgs, check_buff_cond(Cond)],
    [#{id := BuffId}] = util:rand_list_n(NBuffCfgs, weight, 1),
    do_group_buff_rand(Rest, [{GroupId, BuffId} | L]).

%%检测Buff条件
check_buff_cond({dead_partner, DeadCond}) ->
    case [ 1 || Pos <- combat_dict:all_a(), combat_util:is_dead(Pos)] of
        List when is_list(List) ->
            DeadNum = length(List),
            DeadNum >= DeadCond;
        _ ->
            false
    end;
check_buff_cond(_) ->
    true.

%%发送友情点
send_friend_point([], Role) ->
    Role;
send_friend_point([{_Pos, Rid, SrvId, Id} | Rest], Role = #role{m_endless = #m_endless{employ = EmployL}, id = RoleId}) when Rid > 0 andalso {Rid, SrvId} =/= RoleId ->
    Key = {{Rid,SrvId}, Id},
    case lists:keyfind(Key, 1, EmployL) of
        false ->
            send_friend_point(Rest, Role);
        _ ->
            RoleIds = var:get_var(Role, day, ?var_day_endless_employ_friend_point, []),
            case lists:member(Key, RoleIds) of 
                true ->
                    send_friend_point(Rest, Role);
                _ ->
                    case ets:lookup(endless_employ_point, Key) of
                        [{_, Num}] ->
                            case Num < ?endless_day_friend_num of
                                true ->
                                    send_friend_point_mail({Rid, SrvId}),
                                    endless_mgr:update_data({Key, Num + 1}, point),
                                    var:set_var(Role, day, ?var_day_endless_employ_friend_point, [Key | RoleIds]);
                                _ ->
                                    Role
                            end;
                        _ ->
                            send_friend_point_mail({Rid, SrvId}),
                            endless_mgr:update_data({Key, 1}, point),
                            var:set_var(Role, day, ?var_day_endless_employ_friend_point, [Key | RoleIds])
                    end
            end
    end;
send_friend_point([_ | Rest], Role) ->
    send_friend_point(Rest, Role).

%%发送友情点邮件
send_friend_point_mail(Rid) ->
    mail:send(Rid, {?T("支援奖励"), ?T("尊敬的冒险者，无尽试炼中有其他的玩家指名了您的支援英雄参战！赠与您友情点作为答谢！"), [{?assets_friend_point, ?endless_send_friend_point}], [], ?mail_remark_endless}).

%%得到新无尽下一期的类型
get_next_type() ->
    StartUnixTime = date:datetime_to_seconds(?endless_start_date),
    StartDay = date:day_diff(StartUnixTime, date:unixtime()) + 1,
    AllType = endless_data:get_all_type(),
    AllDay = lists:sum(endless_data:get_all_day()),
    NowDay =
        case StartDay rem AllDay of
            0 ->
                AllDay;
            RemDay ->
                RemDay
        end,
    {NextType, LastTime} = do_get_next_type(NowDay, AllType, 1, 0),
    {NextType, LastTime}.


%%得到新无尽下一期的类型
do_get_next_type(NowDay, AllType, Id, OldDays) ->
    case lists:keyfind(Id, 1, AllType) of
        {Id, _Type, DataDay} ->
            NowDays = DataDay + OldDays,
            case NowDays >= NowDay of
                true ->
                    LastTime = (NowDays - NowDay) * ?day_s + date:next_diff(0, 0, 0),
                    case lists:keyfind(Id + 1, 1, AllType) of
                        %%得到下一期
                        {_, NextType, _} ->
                            {NextType, LastTime};
                        %%得不到就是从1开始
                        _ ->
                            case lists:keyfind(1, 1, AllType) of
                                {_, NextType, _} ->
                                    {NextType, LastTime};
                                _ ->
                                    ?ERR("无尽试炼下一类型匹配失败~w 全部类型~w",[1, AllType]),
                                    {0, 0}
                            end
                    end;
                _ ->
                    do_get_next_type(NowDay, AllType, Id + 1, NowDays)
            end;
        _ ->
            ?ERR("无尽试炼新类型匹配失败~w 全部类型~w",[Id, AllType]),
            {0, 0}
    end.

%%得到新无尽的类型
do_get_type(NowDay, AllType, Id, OldDays) ->
    case lists:keyfind(Id, 1, AllType) of
        {Id, Type, DataDay} ->
            NowDays = DataDay + OldDays,
            case NowDays >= NowDay of
                true ->
                    Type;
                _ ->
                    do_get_type(NowDay, AllType, Id + 1, NowDays)
            end;
        _ ->
            ?ERR("无尽试炼新类型匹配失败~w 全部类型~w",[Id, AllType]),
            0
    end.

%%得到排行榜类型
get_new_end_less_rank_type(?endless_type_water) ->
    ?rank_endless_water_round;
get_new_end_less_rank_type(?endless_type_fire) ->
    ?rank_endless_fire_round;
get_new_end_less_rank_type(?endless_type_wind) ->
    ?rank_endless_wind_round;
get_new_end_less_rank_type(?endless_type_light_dark) ->
    ?rank_endless_light_dark_round;
get_new_end_less_rank_type(?endless_type_old) ->
    ?rank_endless_round;
get_new_end_less_rank_type(_Type) ->
    0.

%%触发任务类型
fire_trigger(?endless_type_water, NewMaxId, Role) ->
    role_trigger:fire([#evt_endless_pass_water{round = NewMaxId}, #r_evt_endless_pass_water{round = NewMaxId}], Role);
fire_trigger(?endless_type_fire, NewMaxId, Role) ->
    role_trigger:fire([#evt_endless_pass_fire{round = NewMaxId}, #r_evt_endless_pass_fire{round = NewMaxId}], Role);
fire_trigger(?endless_type_wind, NewMaxId, Role) ->
    role_trigger:fire([#evt_endless_pass_wind{round = NewMaxId}, #r_evt_endless_pass_wind{round = NewMaxId}], Role);
fire_trigger(?endless_type_light_dark, NewMaxId, Role) ->
    role_trigger:fire([#evt_endless_pass_light_dark{round = NewMaxId}, #r_evt_endless_pass_light_dark{round = NewMaxId}], Role);
fire_trigger(?endless_type_old, NewMaxId, Role) ->
    role_trigger:fire([#evt_endless_pass{round = NewMaxId}, #r_evt_endless_pass{round = NewMaxId}], Role);
fire_trigger(Type, _NewMaxId, Role) ->
    ?ERR("玩家~ts id~w触发无尽任务类型失败 类型~w",[Role#role.name, Role#role.id, Type]),
    Role.

%%设置最新通关数
set_new_max_id(MEndless = #m_endless{max_id = MaxId, new_endless_list = NewEndLessList}, Type, CurrentRound, Name, Id) ->
    case Type of
        ?endless_type_old ->
            MaxId1 = max(CurrentRound, MaxId),
            {MaxId1, MEndless#m_endless{max_id = MaxId1}};
        _ ->
            case lists:keyfind(Type, #new_endless.type, NewEndLessList) of
                NewEndLess = #new_endless{max_id = NewMaxId} ->
                    NewMaxId1 = max(CurrentRound, NewMaxId),
                    NewNewEndLess = NewEndLess#new_endless{max_id = NewMaxId1},
                    NewNewEndLessList = lists:keyreplace(Type, #new_endless.type, NewEndLessList, NewNewEndLess),
                    {NewMaxId1, MEndless#m_endless{new_endless_list = NewNewEndLessList}};
                _ ->
                    ?ERR("玩家~ts id~w无尽回合结束类型读取失败type~w,无尽列表~w", [Name, Id, Type, NewEndLessList]),
                    {0, MEndless}

            end
    end.

%%战斗结束同步最大通关和今日已通关
set_endless(Role = #role{m_endless = MEndLess = #m_endless{max_id = MaxId, day_pass = DayPass}},
    ?endless_type_old, PassId, CurrentWave, NewDayReward, StartCombatTime) ->
    NewMaxId = max(MaxId, PassId),
    NewDayPass = util:if_true(CurrentWave > DayPass, CurrentWave, DayPass),
    case date:is_same_day(date:unixtime(), StartCombatTime) of
        %%说明战斗开始和战斗结束在同一天
        true ->
            {Role#role{m_endless = MEndLess#m_endless{max_id = NewMaxId, day_reward = NewDayReward, employ = [], day_pass = NewDayPass}}, NewMaxId};
        _ ->
        %%说明战斗开始和战斗结束在不同一天
            {Role#role{m_endless = MEndLess#m_endless{max_id = NewMaxId, employ = []}}, NewMaxId}
    end;
set_endless(Role = #role{m_endless = MEndLess = #m_endless{new_endless_list = NewEndLessList}},
    Type, PassId, CurrentWave, NewDayReward, StartCombatTime) ->
    NewEndLess = #new_endless{max_id = MaxId, day_pass = DayPass} = lists:keyfind(Type, #new_endless.type, NewEndLessList),
    NewMaxId = max(MaxId, PassId),
    NewDayPass = util:if_true(CurrentWave > DayPass, CurrentWave, DayPass),
    case date:is_same_day(date:unixtime(), StartCombatTime) of
        %%说明战斗开始和战斗结束在同一天
        true ->
            NewNewEndLess = NewEndLess#new_endless{max_id = NewMaxId, day_pass = NewDayPass},
            NewNewEndLessList = lists:keyreplace(Type, #new_endless.type, NewEndLessList, NewNewEndLess),
            {Role#role{m_endless = MEndLess#m_endless{day_reward = NewDayReward, employ = [], new_endless_list = NewNewEndLessList}}, NewMaxId};
        %%说明战斗开始和战斗结束在不同一天
        _ ->
            NewNewEndLess = NewEndLess#new_endless{max_id = NewMaxId},
            NewNewEndLessList = lists:keyreplace(Type, #new_endless.type, NewEndLessList, NewNewEndLess),
            {Role#role{m_endless = MEndLess#m_endless{employ = [], new_endless_list = NewNewEndLessList}}, NewMaxId}
    end.

%%战斗结束上排行榜
combat_over_rank(NRole, ?endless_type_water) ->
    rank_listener:handle(endless_water_round, NRole, 1);
combat_over_rank(NRole, ?endless_type_fire) ->
    rank_listener:handle(endless_fire_round, NRole, 1);
combat_over_rank(NRole, ?endless_type_wind) ->
    rank_listener:handle(endless_wind_round, NRole, 1);
combat_over_rank(NRole, ?endless_type_light_dark) ->
    rank_listener:handle(endless_light_dark_round, NRole, 1);
combat_over_rank(NRole, ?endless_type_old) ->
    rank_listener:handle(endless_round, NRole, 1);
combat_over_rank(NRole, Type) ->
    ?ERR("新无尽战斗结束上排行榜失败玩家:~ts id:~w, 类型~w", [NRole#role.name, NRole#role.id, Type]),
    ok.

%%转换阵法类型
get_sys_information_type(?endless_type_water) ->
    ?FORMATION_SYS_TYPE_ENDLESS_WATER;
get_sys_information_type(?endless_type_fire) ->
    ?FORMATION_SYS_TYPE_ENDLESS_FIRE;
get_sys_information_type(?endless_type_wind) ->
    ?FORMATION_SYS_TYPE_ENDLESS_WIND;
get_sys_information_type(?endless_type_light_dark) ->
    ?FORMATION_SYS_TYPE_ENDLESS_LIGHT_DARK;
get_sys_information_type(_) ->
    ?FORMATION_SYS_TYPE_ENDLESS.

%%得到日志类型
get_log_type(?endless_type_water) ->
    ?log_endless_water;
get_log_type(?endless_type_fire) ->
    ?log_endless_fire;
get_log_type(?endless_type_wind) ->
    ?log_endless_wind;
get_log_type(?endless_type_light_dark) ->
    ?log_endless_light_dark;
get_log_type(_) ->
    ?log_endless.

%%日志上报
log_join(NRole, ?endless_type_water) ->
    log:save(join, {NRole, ?LS("新版无尽"), ?LS("参与水系试炼")});
log_join(NRole, ?endless_type_fire) ->
    log:save(join, {NRole, ?LS("新版无尽"), ?LS("参与火系试炼")});
log_join(NRole, ?endless_type_wind) ->
    log:save(join, {NRole, ?LS("新版无尽"), ?LS("参与风系试炼")});
log_join(NRole, ?endless_type_light_dark) ->
    log:save(join, {NRole, ?LS("新版无尽"), ?LS("参与光暗试炼")});
log_join(NRole, Type) ->
    log:save(join, {NRole, ?LS("功能玩法"), ?LS("无尽试炼"), 1, 0, util:fbin(?LS("类型~w"), [Type])}).

%%判断是否符合同阵营
judge_type(_, ?endless_type_old) ->
    ok;
judge_type(1, ?endless_type_water) ->
    ok;
judge_type(2, ?endless_type_fire) ->
    ok;
judge_type(3, ?endless_type_wind) ->
    ok;
judge_type(4, ?endless_type_light_dark) ->
    ok;
judge_type(5, ?endless_type_light_dark) ->
    ok;
judge_type(_, _) ->
    false.

%%帅选出同阵营英雄
get_same_camp_partner(PartnerList, CampType = 4) ->
    [P || P = #partner{camp_type = CampType1} <- PartnerList, CampType1 =:= CampType orelse CampType1 =:= 5];
get_same_camp_partner(PartnerList, CampType = 5) ->
    [P || P = #partner{camp_type = CampType1} <- PartnerList, CampType1 =:= CampType orelse CampType1 =:= 4];
get_same_camp_partner(PartnerList, CampType) ->
    [P || P = #partner{camp_type = CampType1} <- PartnerList, CampType1 =:= CampType ].