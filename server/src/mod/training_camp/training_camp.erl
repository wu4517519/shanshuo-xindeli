%%----------------------------------------------------
%% 新手训练营
%%
%% @author linguohui
%%----------------------------------------------------
-module(training_camp).
-export([
    init/0
    ,push/2
    ,enter/2
    ,train/4
    ,combat_over/4
    ,reward/2
    ,gm_clean/1
]).
-include("common.hrl").
-include("role.hrl").
-include("training_camp.hrl").
-include("combat.hrl").
-include("unit.hrl").
-include("formation.hrl").

%% @doc gm清空
gm_clean(Role = #role{m_training_camp = TrainingCamp}) ->
    NewTrainingCamp = TrainingCamp#m_training_camp{finish_id = [], first_id = [], formation_id = []},
    NewRole = Role#role{m_training_camp = NewTrainingCamp},
    NewRole.

%% @doc 初始化
init() ->
    #m_training_camp{}.

%% @doc 推送协议
-spec push(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
push(Role = #role{m_training_camp = #m_training_camp{finish_id = Ids}}, Code = 27600) ->
    LowLevels = [Id || {Id, 1} <- training_camp_data:get_low_level()],
    Flag =
    case LowLevels -- Ids of
        [] ->
            ?true;
        _ ->
            ?false
    end,
    role:pack_send(Role, Code, {Ids, Flag}),
    ok;
push(_, _) ->
    ok.

%% @doc 进入关卡界面
-spec enter(#role{}, pos_integer()) -> {ok, boolean(), #role{}} | {false, string()}.
enter(Role = #role{m_training_camp = TrainingCamp = #m_training_camp{first_id = FirstIds, formation_id = FormationId}}, Id) ->
    case check_cond([lev, unlock], Id, Role, #{}) of
        ok ->
            {Flag, NewFirstIds} =
                case lists:member(Id, FirstIds) of
                    true ->
                        {?false, FirstIds};
                    _ ->
                        {?true, [Id | FirstIds]}
                end,
            NewTrainingCamp = TrainingCamp#m_training_camp{first_id = NewFirstIds},
            NewRole = Role#role{m_training_camp = NewTrainingCamp},
            case Flag =:= ?true of
                true ->
                    CampName =
                        case training_camp_data:get_name(Id) of
                            undefined ->
                                ?T("训练营");
                            Name ->
                                Name
                        end,
                    log:save(join, {NewRole, ?LS("新手训练营"), util:fbin(?LS("进入训练_~ts"), [CampName])});
                _ ->
                    ok
            end,
            FormationFlag =
            case lists:member(Id, FormationId) of
                true ->
                    ?true;
                _ ->
                    ?false
            end,
            {ok, Flag, FormationFlag, NewRole};
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 开始挑战
-spec train(#role{}, pos_integer(), pos_integer(), list()) -> {ok, #role{}} | {false, string()}.
train(Role = #role{lev = Lev}, Id, FormationType, PosInfo) ->
    case check_cond([lev, unlock, formation, pos, required_partner, partner], Id, Role, #{formation => FormationType, pos => PosInfo}) of
        ok ->
            case get_atk_defend(PosInfo, Id, Lev, FormationType) of
                {AtkGroup, {BFormationType, TarName, DefendList}} ->
                    CombatArgs = #{on_role_combat_end => {?MODULE, combat_over, [Id]}
                        ,formation => [{?COMBAT_GROUP_A, FormationType, 1}, {?COMBAT_GROUP_B, BFormationType, 1}]
                        ,target_role_name => TarName
                        ,ext_args => [{is_show_panel, false}]},
                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_TRAINING_CAMP, AtkGroup, [DefendList], CombatArgs) of
                        {ok, _CombatPid} ->
                            ok;
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("训练失败")}
                    end;
                _ ->
                    {false, ?T("没有对应怪物")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 战斗结束
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{pid = Pid, m_training_camp = #m_training_camp{finish_id = FinishIds}},
    #combat_result{result = Result}, #combat{},
    Id) ->
    case lists:member(Id, FinishIds) of
        true ->
            {ok, Role};
        _ ->
            %%第一次挑战
            CampName =
                case training_camp_data:get_name(Id) of
                    undefined ->
                        ?T("训练营");
                    Name ->
                        Name
                end,
            log:save(join, {Role, ?LS("新手训练营"), util:fbin(?LS("开始挑战_~ts"), [CampName])}),
            case Result of
                ?COMBAT_RESULT_WIN ->
                    log:save(task, {Role, 0, Id, CampName, 100, ?LS("新手训练营"), ?LS("战斗胜利")}),
                    role:apply(async, Pid, {?MODULE, reward, [Id]}),
                    {ok, Role};
                _ ->
                    log:save(task, {Role, 0, Id, CampName, 100, ?LS("新手训练营"), ?LS("战斗失败")}),
                    {ok, Role}
            end
    end.

%% @doc 奖励回调
-spec reward(#role{}, pos_integer()) -> {ok, #role{}}.
reward(Role = #role{m_training_camp = TrainingCamp = #m_training_camp{finish_id = FinishIds}}, Id) ->
    case training_camp_data:get_reward(Id) of
        RewardList when is_list(RewardList) ->
            Gain = format:val_to_gain(RewardList, training_camp),
            case role_gain:do_notice(Role, Gain) of
                {ok, GainRole} ->
                    NewFinishIds = [Id | FinishIds],
                    NewTrainingCamp = TrainingCamp#m_training_camp{finish_id = NewFinishIds},
                    NewRole = GainRole#role{m_training_camp = NewTrainingCamp},
%%                    log:save(join, {GainRole, ?LS("功能玩法"), ?LS("新手训练营")}),
                    log:log_gain(Gain, Role, GainRole, ?LS("新手训练营"), ?LS("通关奖励")),
                    push(NewRole, 27600),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%% 检查条件
check_cond([], _, _, _) ->
    ok;
check_cond([lev | Rest], Id, Role = #role{lev = Lev}, Args) ->
    LevLimit = ?training_camp_lev_limit,
    case Lev >= LevLimit of
        true ->
            check_cond(Rest, Id, Role, Args);
        _ ->
            {false, ?T("你的等级不够")}
    end;
check_cond([unlock | Rest], Id, Role = #role{m_training_camp = #m_training_camp{finish_id = Ids}}, Args) ->
    case training_camp_data:get_unlock_id(Id) of
        [] ->
            check_cond(Rest, Id, Role, Args);
        LockIds when is_list(LockIds) ->
            case LockIds -- Ids of
                [] ->
                    check_cond(Rest, Id, Role, Args);
                _ ->
                    {false, ?T("该训练内容还未解锁")}
            end;
        _ ->
            {false, ?T("没有该训练内容")}
    end;
check_cond([formation | Rest], Id, Role, Args = #{formation := FormationType}) ->
    case training_camp_data:get_formation_type(Id) of
        {?false, FormationType} ->
            check_cond(Rest, Id, Role, Args);
        {?false, _} ->
            {false, ?T("不能选择该阵法")};
        {?true, _} ->
            check_cond(Rest, Id, Role, Args);
        _ ->
            {false, ?T("没有该阵法类型")}
    end;
check_cond([pos | Rest], Id, Role, Args = #{pos := PosInfo}) ->
    case PosInfo of
        [] ->
            {false, ?T("至少要上阵一个英雄")};
        _ ->
            AllPos = [Pos || {Pos, _} <- PosInfo],
            case erlang:length(AllPos) =:= erlang:length(lists:usort(AllPos)) of
                true ->
                    case training_camp_data:get_ban_pos(Id) of
                        BanPos when is_list(BanPos) ->
                            case length(AllPos -- BanPos) =:= length(AllPos) of
                                true ->
                                    check_cond(Rest, Id, Role, Args);
                                _ ->
                                    {false, ?T("英雄上阵了被禁止的位置")}
                            end;
                        _ ->
                            check_cond(Rest, Id, Role, Args)
                    end;
                _ ->
                    {false, ?T("同一个位置上不能上阵多个英雄")}
            end
    end;
check_cond([required_partner | Rest], Id, Role, Args = #{pos := PosInfo}) ->
    case training_camp_data:get_required_partner(Id) of
        RequiredPartner when is_list(RequiredPartner) ->
            RequiredIds = [RId || {RId, _} <- RequiredPartner],
            RoleIds = [RolePId || {_, RolePId} <- PosInfo],
            case RequiredIds -- RoleIds of
                [] ->
                    check_cond(Rest, Id, Role, Args#{required_ids => RequiredIds});
                _ ->
                    {false, ?T("有必选的英雄没有上阵")}
            end;
        _ ->
            check_cond(Rest, Id, Role, Args#{required_ids => []})
    end;
check_cond([partner | Rest], Id, Role, Args = #{pos := PosInfo, required_ids := RequiredIds}) ->
    RoleIds = [RolePId || {_, RolePId} <- PosInfo],
    case training_camp_data:get_partner(Id) of
        SelectList when is_list(SelectList) ->
            AllIds = SelectList ++ RequiredIds,
            case RoleIds -- AllIds of
                [] ->
                    case SelectList of
                        [] ->
                            check_cond(Rest, Id, Role, Args);
                        _ ->
                            case length(SelectList -- RoleIds) < length(SelectList) of
                                true ->
                                    check_cond(Rest, Id, Role, Args);
                                _ ->
                                    {false, ?T("请至少在选择框选择一名英雄上阵")}
                            end
                    end;
                _ ->
                    {false, ?T("有英雄不可上阵")}
            end;
        _ ->
            {false, ?T("没有可上阵的英雄")}
    end;
check_cond(_, _, _, _) ->
    {false, ?T("参数错误")}.

%%获得关卡战斗信息
get_atk_defend(PosInfo, Id, Lev, FormationType) ->
    case get_defend(Id, Lev) of
        {BFormationType, TarName, DefendList} ->
            case get_atk(PosInfo, Lev, [], FormationType) of
                AtkGroup when is_list(AtkGroup) ->
                    {AtkGroup, {BFormationType, TarName, DefendList}};
                {false, Reason} ->
                    {false, Reason}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%%获得防守方
get_defend(Id, Lev) ->
    DefendId = training_camp_data:get_defend_id(Id),
    #unit_data{formation = {BFormationType, _BFormationLev}, name = TarName} = unit_data:get(DefendId),
    case unit_monster:gen_fight_objects(Lev, DefendId) of
        [] ->
            {false, ?T("怪物配置有问题")};
        [DefendList | _] ->
            {BFormationType, TarName, DefendList}
    end.

%%获得攻击方
get_atk([], _, OldAtkList, _) ->
    OldAtkList;
get_atk([{Pos, BaseId} | Rest], Lev, OldAtkList, FormationType) ->
    case unit_monster:gen_fight_objects(Lev, BaseId) of
        [] ->
            {false, ?T("怪物配置有问题")};
        [DefendList | _] ->
            NewDefendList = get_pos(DefendList, Pos, [], FormationType),
            get_atk(Rest, Lev, NewDefendList ++ OldAtkList, FormationType)
    end;
get_atk(_, _, OldAtkList, _) ->
    OldAtkList.

%%改变站位
get_pos([], _, FightObjectList, _) ->
    FightObjectList;
get_pos([FightObject = #fight_object{}| DefendList], Pos, FightObjectList, FormationType) ->
    Pos2 =
    case formation_data:get_formation(FormationType) of
        #formation_data{pos = FightPos} ->
            case list_util:keyfind(Pos, FightPos) of
                Pos1 when is_integer(Pos1) ->
                    Pos1;
                _ ->
                    Pos
            end;
        _ ->
            Pos
    end,
    NewFightObject = FightObject#fight_object{pos = Pos2},
    get_pos(DefendList, Pos, [NewFightObject | FightObjectList], FormationType);
get_pos(_, _, FightObjectList, _) ->
    FightObjectList.
