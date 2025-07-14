%%----------------------------------------------------
%% 精灵布阵
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
-module(sprite_formation).
-export([
    get_sprite_formation/2
    ,get_sprite_formation/3
    ,push/3
    ,push/2
    ,save_plan/2
    ,save_name/2
    ,save_sprites/2
    ,save_sprites_by_plan/2
    ,clear_up_sprites/1
    ,clear_up_sprites/2
    ,init_plan_list/0
    ,buy_plan/2
    ,get_type_info/3
    ,judge_panel/3
    ,change_team_sort/3
    ,sprite_tree_set_sprites/2
    ,sprite_tree_set_sprites/3
    ,init_formation_list/1
    ,login/1
    ,make_same_bid/3
    ,compound_exchange_sprites/3
    ,add_pos/1
]).
-include("common.hrl").
-include("role.hrl").
-include("sprite.hrl").
-include("package.hrl").
-include("item.hrl").
-include("formation.hrl").

%% @doc 登录时初始化新加的阵法类型
login(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{formation_list = FormationList, sprites = Sprites}}) ->
    NewFormationList = login_init(?all_formation_type, FormationList, Sprites),
    NewSpriteTree = SpriteTree#m_sprite_tree{formation_list = NewFormationList},
    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
    {ok, NewRole}.

%% @doc 古树增加格子时 阵容和方案也增加格子
-spec add_pos(#role{}) -> #role{}.
add_pos(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{break_lev = BreakLev, plan_list = PlanList, formation_list = FormationList}}) ->
    MaxPos = sprite_data:get_limit_sprite_num(BreakLev),
    AllPos = lists:seq(1, MaxPos),
    {NewPlanList, NewFormationList} = do_add_pos(AllPos, PlanList ++ FormationList, [], []),
    NewSpriteTree = SpriteTree#m_sprite_tree{plan_list = NewPlanList, formation_list = NewFormationList},
    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
    NewRole.

%% @doc 战斗得到对应类型的精灵
-spec get_type_info(#role{} | #role_robot{}, pos_integer(), pos_integer()) -> list().
get_type_info(Role = #role{m_sprite_tree = #m_sprite_tree{formation_list = FormationList}}, Type, Team) ->
    case lists:keyfind(Type, #formation_sprite.type, FormationList) of
        #formation_sprite{team_list = TeamList} ->
            case lists:keyfind(Team, #team_sprite.team, TeamList) of
                #team_sprite{team_sprites = TeamSprites} ->
                    TeamSprites;
                _ ->
                    []
            end;
        _ ->
            ?ERR("玩家~ts id~w 战斗时请求精灵阵法类型错误 ~w",[Role#role.name, Role#role.id, Type]),
            []
    end;
get_type_info(Role = #role_robot{m_sprite_tree = #m_sprite_tree{formation_list = FormationList}}, Type, Team) ->
    case lists:keyfind(Type, #formation_sprite.type, FormationList) of
        #formation_sprite{team_list = TeamList} ->
            case lists:keyfind(Team, #team_sprite.team, TeamList) of
                #team_sprite{team_sprites = TeamSprites} ->
                    TeamSprites;
                _ ->
                    []
            end;
        _ ->
            ?ERR("玩家~ts id~w 战斗时请求精灵阵法类型错误 ~w",[Role#role_robot.name, Role#role_robot.id, Type]),
            []
    end;
get_type_info(_, _, _) ->
    [].

%% @doc 古树上阵精灵时给各阵容中该位置是空的阵容上精灵
- spec sprite_tree_set_sprites(#role{}, pos_integer(), pos_integer()) -> #role{}.
sprite_tree_set_sprites(Role, Pos, Bid) ->
    sprite_tree_set_sprites(Role, [{Pos, Bid}]).

%% @doc 古树上阵精灵时给各阵容中该位置是空的阵容上精灵
- spec sprite_tree_set_sprites(#role{}, list()) -> #role{}.
sprite_tree_set_sprites(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{formation_list = FormationList}}, Info) ->
    AllSpritesBids = get_all_sprites_bid(Role),
    NewFormationList = do_sprite_tree_set_sprites(FormationList, Info, AllSpritesBids, []),
    NewSpriteTree = SpriteTree#m_sprite_tree{formation_list = NewFormationList},
    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
    NewRole.

%% @doc 初始化精灵方案
init_plan_list() ->
    InitList = sprite_data:get_all_sprites_plan(),
    do_init_plan_list(InitList, []).

%% @doc 初始化精灵布阵
init_formation_list(Sprites) ->
    do_init_formation_list(?all_formation_type, Sprites, []).

%% @doc 推送协议
-spec push(#role{}, pos_integer()) -> ok.
push(#role{m_sprite_tree = #m_sprite_tree{plan_list = PlanList}}, Code = 26556) ->
    sys_conn:pack_send(Code, {PlanList}),
    ok;
push(_Role, Code) ->
    ?ERR("精灵布阵协议请求错误，协议号:~w",[Code]),
    ok.

%% @doc 推送协议
-spec push(#role{}, pos_integer(), list()) -> ok.
push(_Role, Code = 26555, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_Role, Code = 26559, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_Role, Code, _Data) ->
    ?ERR("精灵布阵协议请求错误，协议号:~w",[Code]),
    ok.

%% @doc 获得精灵阵法信息
-spec get_sprite_formation(#role{}, pos_integer()) -> ok.
get_sprite_formation(Role, Type) ->
    get_sprite_formation(Role, Type, all).

%% @doc 获得精灵阵法信息
-spec get_sprite_formation(#role{}, pos_integer(), atom() | pos_integer()) -> ok.
get_sprite_formation(Role = #role{m_sprite_tree = #m_sprite_tree{formation_list = FormationList}}, Type, all) ->
    case lists:keyfind(Type, #formation_sprite.type, FormationList) of
        #formation_sprite{team_list = TeamList} ->
            PushTeamList = [{Team, Sprites, PlanId} || #team_sprite{team = Team, team_sprites = Sprites, plan_id = PlanId} <- TeamList],
            Data = {Type, PushTeamList},
            push(Role, 26555, Data),
            ok;
        _ ->
            PushTeamList = [],
            Data = {Type, PushTeamList},
            push(Role, 26555, Data),
            ?ERR("玩家~ts id~w 请求精灵阵法类型错误 ~w",[Role#role.name, Role#role.id, Type]),
            ok
    end;
%%get_sprite_formation(Role = #role{m_sprite_tree = #m_sprite_tree{formation_list = FormationList, sprites = TreeSprites}}, Type, Team) when is_integer(Team) ->
%%    Flag =
%%        case lists:keyfind(Type, #formation_sprite.type, FormationList) of
%%            #formation_sprite{team_list = TeamList} ->
%%                case lists:keyfind(Team, #team_sprite.team, TeamList) of
%%                    #team_sprite{team_sprites = Sprites, plan_id = PlanId} ->
%%                        PushTeamList = [{Team, Sprites, PlanId}],
%%                        Data = {Type, PushTeamList},
%%                        push(Role, 26555, Data),
%%                        ok;
%%                    _ ->
%%                        false
%%                end;
%%            _ ->
%%                false
%%        end,
%%    case Flag of
%%        false when Team =:= 1 ->
%%            PushTeamList = [{Team, TreeSprites, 0}],
%%            Data = {Type, PushTeamList},
%%            push(Role, 26555, Data),
%%            ok;
%%        _ ->
%%            PushTeamList = [{Team, [], 0}],
%%            Data = {Type, PushTeamList},
%%            push(Role, 26555, Data),
%%            ok
%%    end;
get_sprite_formation(Role, Type, Team) ->
    ?ERR("玩家:~ts id:~w请求精灵队伍异常 类型~w 队伍~w", [Role#role.name, Role#role.id, Type, Team]),
    ok.

%% @doc 精灵方案保存
-spec save_plan(#role{}, tuple()) -> {ok, #role{}} | {false, string()}.
%%在方案上修改
save_plan(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{plan_list = PlanList, formation_list = FormationList}}, {Id, Info, _Type, 0}) ->
    case check_save_plan([pos, bid, type], Role, Info) of
        ok ->
            case lists:keyfind(Id, #sprite_plan.id, PlanList) of
                SpritePlan = #sprite_plan{} ->
                    NewSpritePlan = SpritePlan#sprite_plan{plan_sprites = Info},
                    NewPlanList = lists:keyreplace(Id, #sprite_plan.id, PlanList, NewSpritePlan),
                    NewFormationList = clear_plan_id(FormationList, Id, []),
                    NewSpriteTree = SpriteTree#m_sprite_tree{plan_list = NewPlanList, formation_list = NewFormationList},
                    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
                    push(NewRole, 26559, {NewSpritePlan}),
                    {ok, NewRole};
                _ ->
                    {false, ?T("没有该方案可选择")}
            end;
        {false, Reason} ->
            {false, Reason}
    end;
%%用其他类型的阵容保存为方案
save_plan(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{plan_list = PlanList, formation_list = FormationList}}, {Id, Info, Type, Team}) ->
    case check_save_plan([pos, bid, type], Role, Info) of
        ok ->
            case lists:keyfind(Id, #sprite_plan.id, PlanList) of
                SpritePlan = #sprite_plan{} ->
                    NewSpritePlan = SpritePlan#sprite_plan{plan_sprites = Info},
                    NewPlanList = lists:keyreplace(Id, #sprite_plan.id, PlanList, NewSpritePlan),
                    ClearFormationList = clear_plan_id(FormationList, Id, []),
                    NewFormationList = save_team_plan_id(ClearFormationList, Type, Team, Id),
                    NewSpriteTree = SpriteTree#m_sprite_tree{plan_list = NewPlanList, formation_list = NewFormationList},
                    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
                    push(NewRole, 26559, {NewSpritePlan}),
                    get_sprite_formation(NewRole, Type),
                    {ok, NewRole};
                _ ->
                    {false, ?T("没有该方案可选择")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 精灵方案保存名字
-spec save_name(#role{}, tuple()) ->  {ok, #role{}} | {false, string()}.
save_name(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{plan_list = PlanList}}, {Id, Name}) ->
    SetName = ?l2b([string_util:trim(?b2l(Name))]),
    NLen = string_util:utf8_len(SetName),
    case keyword:check(name, SetName) of
        false ->
            {false, ?T("名字不合法")};
        _ when NLen < 1 orelse NLen > 6 ->
            {false, ?T("名字长度不对")};
        true ->
            case lists:keyfind(Id, #sprite_plan.id, PlanList) of
                SpritePlan = #sprite_plan{} ->
                    NewSpritePlan = SpritePlan#sprite_plan{name = SetName},
                    NewPlanList = lists:keyreplace(Id, #sprite_plan.id, PlanList, NewSpritePlan),
                    NewSpriteTree = SpriteTree#m_sprite_tree{plan_list = NewPlanList},
                    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
                    push(NewRole, 26559, {NewSpritePlan}),
                    {ok, NewRole};
                _ ->
                    {false, ?T("没有该方案可选择")}
            end
    end.

%% @doc 精灵布阵自主保存
-spec save_sprites(#role{}, tuple()) ->  {ok, #role{}} | {false, string()}.
save_sprites(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{formation_list = FormationList}}, {Type, Team, Info}) ->
    case check_save_sprites([pos, bid, team, type, arena_champion], Role, Info, Type, Team) of
        ok ->
            case lists:keyfind(Type, #formation_sprite.type, FormationList) of
                FormationSprite = #formation_sprite{team_list = TeamList} ->
                    NewTeamSprite =
                        case lists:keyfind(Team, #team_sprite.team, TeamList) of
                            %%之前保存过此队伍的阵法
                            TeamSprite = #team_sprite{} ->
                                TeamSprite#team_sprite{team_sprites = Info, plan_id = 0};
                            %%之前没有保存过此队伍的阵法
                            _ ->
                                #team_sprite{team = Team, team_sprites = Info}
                        end,
                    NewTeamList = lists:keystore(Team, #team_sprite.team, TeamList, NewTeamSprite),
                    NewFormationSprite = FormationSprite#formation_sprite{team_list = NewTeamList},
                    NewFormationList = lists:keystore(Type, #formation_sprite.type, FormationList, NewFormationSprite),
                    NewSpriteTree = SpriteTree#m_sprite_tree{formation_list = NewFormationList},
                    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
                    get_sprite_formation(NewRole, Type),
                    save_other_type_information(Type, NewRole),
                    {ok, NewRole};
                _ ->
                    ?ERR("玩家~ts id~w 请求精灵阵法类型错误 ~w",[Role#role.name, Role#role.id, Type]),
                    {false, ?T("没有对应的阵法类型")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 精灵布阵使用方案保存
-spec save_sprites_by_plan(#role{}, tuple()) ->  {ok, #role{}} | {false, string()}.
save_sprites_by_plan(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{formation_list = FormationList}}, {Type, Team, Id}) ->
    case check_save_sprites_by_plan([id, pos, bid, team, type, arena_champion], Role, #{id =>Id, type => Type, team => Team}) of
        {ok, Info} ->
            case lists:keyfind(Type, #formation_sprite.type, FormationList) of
                FormationSprite = #formation_sprite{team_list = TeamList} ->
                    NewTeamSprite =
                        case lists:keyfind(Team, #team_sprite.team, TeamList) of
                            %%之前保存过此队伍的阵法
                            TeamSprite = #team_sprite{} ->
                                TeamSprite#team_sprite{team_sprites = Info, plan_id = Id};
                            %%之前没有保存过此队伍的阵法
                            _ ->
                                #team_sprite{team = Team, team_sprites = Info, plan_id = Id}
                        end,
                    NewTeamList = lists:keystore(Team, #team_sprite.team, TeamList, NewTeamSprite),
                    NewFormationSprite =  FormationSprite#formation_sprite{team_list = NewTeamList},
                    NewFormationList = lists:keyreplace(Type, #formation_sprite.type, FormationList, NewFormationSprite),
                    NewSpriteTree = SpriteTree#m_sprite_tree{formation_list = NewFormationList},
                    Role1 = Role#role{m_sprite_tree = NewSpriteTree},
                    %%删除同类型其他队伍里多的精灵
                    NewRole = delete_same_team_sprites(Type, Team, Role1),
                    get_sprite_formation(NewRole, Type),
                    save_other_type_information(Type, NewRole),
                    {ok, NewRole};
                _ ->
                    ?ERR("玩家~ts id~w 请求精灵阵法类型错误 ~w",[Role#role.name, Role#role.id, Type]),
                    {false, ?T("没有对应的阵法类型")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 整理一遍方案和阵法上的精灵 羽化精灵时调用 判断是否是消耗精灵物品
-spec clear_up_sprites(#role{}, list()) -> #role{}.
clear_up_sprites(Role, SellList) ->
    case is_sprite(SellList) of
        true ->
            NewRole = clear_up_sprites(Role),
            NewRole;
        _ ->
            Role
    end.

%% @doc 整理一遍方案和阵法上的精灵 精灵被消失时调用
-spec clear_up_sprites(#role{}) -> #role{}.
clear_up_sprites(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{formation_list = FormationList, plan_list = PlanList}}) ->
    AllBids = get_all_sprites_bid(Role),
    NewPlanList = clear_up_plan(PlanList, AllBids, []),
    NewFormationList = clear_up_formation(FormationList, AllBids, []),
    NewSpriteTree = SpriteTree#m_sprite_tree{formation_list = NewFormationList, plan_list = NewPlanList},
    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
    NewRole.

%% @doc 购买精灵方案
-spec buy_plan(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
buy_plan(Role, Id) ->
    case check_buy_plan([id, loss], Role, #{id => Id}) of
        {ok, Name, Loss} ->
            Expend = format:val_to_loss(Loss, sprite_formation),
            case role_gain:do_notice(Role, Expend) of
                {ok, LossRole = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{plan_list = PlanList}}} ->
                    NewSpritePlan = #sprite_plan{id = Id, name = Name},
                    NewPlanList = [NewSpritePlan | PlanList],
                    NewSpriteTree = SpriteTree#m_sprite_tree{plan_list = NewPlanList},
                    NewRole = LossRole#role{m_sprite_tree = NewSpriteTree},
                    push(NewRole, 26559, {NewSpritePlan}),
                    log:log_gain(Expend, Role, LossRole, ?LS("精灵方案"), ?T("购买精灵方案")),
                    {ok, NewRole}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 是否需要弹提示框
-spec judge_panel(#role{}, pos_integer(), pos_integer()) -> ok | false.
judge_panel(Role = #role{m_sprite_tree = #m_sprite_tree{plan_list = PlanList, formation_list = FormationList}}, Bid, Num) ->
    HasBidsNum = length(get_all_sprites_bid(Role, Bid)),
    case Num > HasBidsNum of
        true ->
            false;
        _ ->
            LastNum = HasBidsNum - Num,
            case check_formation_bid_num(FormationList, LastNum, Bid) of
                ok ->
                    case check_plan_bid_num(PlanList, LastNum, Bid) of
                        ok ->
                            false;
                        {false, Name} ->
                            {ok, 1, 0, Name}
                    end;
                {false, Type} ->
                    {ok, 0, Type, <<>>}
            end

    end.

%% @doc 多队伍保存精灵布阵队伍顺序调整（跨服竞技场、巅峰冠军赛）
-spec change_team_sort(#role{}, pos_integer(), list()) -> {ok, #role{}} | {false, string()}.
change_team_sort(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{formation_list = FormationList}}, Type, SortList) ->
    case check_change_team_sort([type, list], Role, Type, SortList) of
        ok ->
            case lists:keyfind(Type, #formation_sprite.type, FormationList) of
                FormationSprite = #formation_sprite{team_list = TeamList} ->
                    NewTeamList = do_change_team_sort(SortList, TeamList, []),
                    NewFormationSprite = FormationSprite#formation_sprite{team_list = NewTeamList},
                    NewFormationList = lists:keystore(Type, #formation_sprite.type, FormationList, NewFormationSprite),
                    NewSpriteTree = SpriteTree#m_sprite_tree{formation_list = NewFormationList},
                    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
                    get_sprite_formation(NewRole, Type),
                    save_other_type_information(Type, NewRole),
                    {ok, NewRole};
                _ ->
                    ?ERR("玩家~ts id~w 请求精灵阵法类型错误 ~w",[Role#role.name, Role#role.id, Type]),
                    {false, ?T("没有对应的阵法类型")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 精灵合成时替换更高星的 去掉已经没有的低星
-spec compound_exchange_sprites(#role{}, pos_integer(), pos_integer()) -> #role{}.
compound_exchange_sprites(Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{plan_list = PlanList, formation_list = FormationList}}, Bid, ExchangeBid) ->
    AllHasBids = get_all_sprites_bid(Role),
    NewFormationList = do_exchange_formation_list(FormationList, Bid, ExchangeBid, AllHasBids, []),
    NewPlanList = do_exchange_plan(PlanList, Bid, ExchangeBid, AllHasBids, []),
    NewSpriteTree = SpriteTree#m_sprite_tree{plan_list = NewPlanList, formation_list = NewFormationList},
    NewRole = Role#role{m_sprite_tree = NewSpriteTree},
    NewRole.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%检查精灵布阵自主保存
check_save_sprites([], _Role, _Info, _Type, _Team) ->
    ok;
check_save_sprites([pos | Rest], Role = #role{m_sprite_tree = #m_sprite_tree{sprites = RoleSprites}}, Info, Type, Team) ->
    case do_check_pos(Info, RoleSprites, []) of
        ok ->
            check_save_sprites(Rest, Role, Info, Type, Team);
        {false, Reason} ->
            {false, Reason}
    end;
check_save_sprites([team | Rest], Role, Info, Type, Team) ->
    case lists:member(Type, ?all_more_team_type) of
        true ->
            case Team =< 3 of
                true ->
                    check_save_sprites(Rest, Role, Info, Type, Team);
                _ ->
                    {false, ?T("队伍参数错误")}
            end;
        _ when Team =:= 1->
            check_save_sprites(Rest, Role, Info, Type, Team);
        _ ->
            {false, ?T("队伍参数错误")}
    end;
check_save_sprites([bid | Rest], Role = #role{m_sprite_tree = #m_sprite_tree{formation_list = FormationList}}, Info, Type, Team) ->
    SpritesBids = [Bid || {_Pos, Bid} <- Info, Bid > 0],
    AllSpritesBids = get_all_sprites_bid(Role),
    case lists:keyfind(Type, #formation_sprite.type, FormationList) of
        #formation_sprite{team_list = TeamList} ->
            UseSpritesBids = get_other_team_sprites(TeamList, Team, []),
            RealSpritesBids = AllSpritesBids -- UseSpritesBids,
            case check_has_bid(SpritesBids, RealSpritesBids) of
                ok ->
                    check_save_sprites(Rest, Role, Info, Type, Team);
                {false, Reason} ->
                    {false, Reason}
            end;
        _ ->
            ?ERR("玩家~ts id~w 请求精灵阵法类型错误 ~w",[Role#role.name, Role#role.id, Type]),
            {false, ?T("没有对应的阵法类型")}
    end;
check_save_sprites([type | Rest], Role, Info, Type, Team) ->
    case check_same_type(Info) of
        ok ->
            check_save_sprites(Rest, Role, Info, Type, Team);
        {false, Reason} ->
            {false, Reason}
    end;
check_save_sprites([arena_champion | Rest], Role, Info, Type, Team) ->
    case Type =:= ?FORMATION_SYS_TYPE_ARENA_CHAMPION of
        true ->
            case sys_env:get(arena_champion_set_formation) == ?true andalso sys_env:get(arena_cluster_champion_set_formation) == ?true of
                true ->
                    check_save_sprites(Rest, Role, Info, Type, Team);
                _ ->
                    {false, ?T("当前状态不能更新阵法")}
            end;
        _ ->
            check_save_sprites(Rest, Role, Info, Type, Team)
    end;
check_save_sprites(_, _Role, _Info, _Type, _Team) ->
    {false, ?T("参数错误")}.

%%得到同类型其他队伍的精灵Bid
get_other_team_sprites([], _Team, UseSpritesBids) ->
    UseSpritesBids;
get_other_team_sprites([#team_sprite{team = Team} | Rest], Team, UseSpritesBids) ->
    get_other_team_sprites(Rest, Team, UseSpritesBids);
get_other_team_sprites([#team_sprite{team_sprites = TeamSprites} | Rest], Team, UseSpritesBids) ->
    TeamSprites1 = [Bid || {_Pos, Bid} <- TeamSprites, Bid > 0 ],
    get_other_team_sprites(Rest, Team, TeamSprites1 ++ UseSpritesBids).

%%精灵布阵队伍顺序调整
check_change_team_sort([], _Role, _Type, _Team) ->
    ok;
check_change_team_sort([type | Rest], Role, Type, Team) ->
    case lists:member(Type, [?FORMATION_SYS_TYPE_ARENA_CLUSTER_ATK, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_DEF, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION]) of
        true ->
            check_change_team_sort(Rest, Role, Type, Team);
        _ ->
            {false, ?T("类型错误")}
    end;
check_change_team_sort([list | Rest], Role, Type, Team) ->
    List = [1,2,3],
    NList = lists:usort([Tid || {Tid, _} <- Team]),
    NOldList = lists:usort([OTid || {_, OTid} <- Team]),
    case NList =:= List andalso NOldList =:= List of
        true ->
            check_change_team_sort(Rest, Role, Type, Team);
        _ ->
            {false, ?T("参数错误")}
    end;
check_change_team_sort(_, _Role, _Type, _Team) ->
    {false, ?T("参数错误")}.

do_change_team_sort([], _TeamList, Acc) ->
    lists:keysort(#team_sprite.team, Acc);
do_change_team_sort([{NSort, OSort} | Rest], TeamList, Acc) ->
    case lists:keyfind(OSort, #team_sprite.team, TeamList) of
        %%之前保存过此队伍的阵法
        TeamSprite = #team_sprite{} ->
            do_change_team_sort(Rest, TeamList, [TeamSprite#team_sprite{team = NSort} | Acc]);
        %%之前没有保存过此队伍的阵法
        _ ->
            do_change_team_sort(Rest, TeamList, [#team_sprite{team = NSort} | Acc])
    end.

%%检查精灵方案保存
check_save_plan([], _Role, _Info) ->
    ok;
check_save_plan([pos | Rest], Role = #role{m_sprite_tree = #m_sprite_tree{sprites = RoleSprites}}, Info) ->
    case do_check_pos(Info, RoleSprites, []) of
        ok ->
            check_save_plan(Rest, Role, Info);
        {false, Reason} ->
            {false, Reason}
    end;
check_save_plan([bid | Rest], Role, Info) ->
    SpritesBids = [Bid || {_Pos, Bid} <- Info, Bid > 0],
    AllSpritesBids = get_all_sprites_bid(Role),
    case check_has_bid(SpritesBids, AllSpritesBids) of
        ok ->
            check_save_plan(Rest, Role, Info);
        {false, Reason} ->
            {false, Reason}
    end;
check_save_plan([type | Rest], Role, Info) ->
    case check_same_type(Info) of
        ok ->
            check_save_plan(Rest, Role, Info);
        {false, Reason} ->
            {false, Reason}
    end;
check_save_plan(_, _Role, _Info) ->
    {false, ?T("参数错误")}.

%%检查位置
do_check_pos([], _RoleSprites, _OldInfo) ->
    ok;
do_check_pos([{Pos, _Bid} | Rest], RoleSprites, OldInfo) ->
    case lists:member(Pos, [1,2,3,4]) of
        true ->
            case lists:member(Pos, OldInfo) of
                false ->
                    case lists:keyfind(Pos, 1, RoleSprites) of
                        {_, _AddId} ->
                            do_check_pos(Rest, RoleSprites, [Pos | OldInfo]);
                        _ ->
                            {false, ?T("上阵了未解锁的位置")}
                    end;
                _ ->
                    {false, ?T("同个位置上保存了多个精灵")}
            end;
        _ ->
            {false, ?T("没有相应的位置")}
    end;
do_check_pos(_Rest, _RoleSprites, _OldInfo) ->
    {false, ?T("精灵参数错误")}.

%%检查对应的精灵是否符合条件 是否同Bid 是否拥有 是否是精灵bid
check_has_bid([], _AllSpritesBids) ->
    ok;
check_has_bid([Bid | Rest], AllSpritesBids) ->
    case lists:member(Bid, Rest) of
        false ->
            case lists:member(Bid, AllSpritesBids) of
                true ->
                    case item_data:get(Bid) of
                        #item_base{type = ?item_type_sprite} ->
                            check_has_bid(Rest, AllSpritesBids);
                        _ ->
                            {false, ?T("上阵了非精灵单位")}
                    end;
                _ ->
                    {false, ?T("未拥有对应的精灵")}
            end;
        _ ->
            {false, ?T("上阵了相同的精灵")}
    end.

%%检查精灵布阵使用方案保存
check_save_sprites_by_plan([], _Role, #{info := Info}) ->
    {ok, Info};
check_save_sprites_by_plan([id | Rest], Role = #role{m_sprite_tree = #m_sprite_tree{plan_list = PlanList}}, Args = #{id := Id}) ->
    case lists:keyfind(Id, #sprite_plan.id, PlanList) of
        #sprite_plan{plan_sprites = []} ->
            {false, ?T("为空的方案不允许装配")};
        #sprite_plan{plan_sprites = Info} ->
            case length([1 || {_Pos, 0} <- Info]) =:= length(Info) of
                true ->
                    {false, ?T("为空的方案不允许装配")};
                _ ->
                    check_save_sprites_by_plan(Rest, Role, Args#{info => Info})
            end;
        _ ->
            {false, ?T("没有该方案")}
    end;
check_save_sprites_by_plan([pos | Rest], Role = #role{m_sprite_tree = #m_sprite_tree{sprites = RoleSprites}}, Args = #{info := Info}) ->
    case do_check_pos(Info, RoleSprites, []) of
        ok ->
            check_save_sprites_by_plan(Rest, Role, Args);
        {false, Reason} ->
            {false, Reason}
    end;
check_save_sprites_by_plan([team | Rest], Role, Args = #{type := Type, team := Team}) ->
    case lists:member(Type, ?all_more_team_type) of
        true ->
            case Team =< 3 of
                true ->
                    check_save_sprites_by_plan(Rest, Role, Args);
                _ ->
                    {false, ?T("队伍参数错误")}
            end;
        _ when Team =:= 1->
            check_save_sprites_by_plan(Rest, Role, Args);
        _ ->
            {false, ?T("队伍参数错误")}
    end;
check_save_sprites_by_plan([bid | Rest], Role, Args = #{info := Info}) ->
    SpritesBids = [Bid || {_Pos, Bid} <- Info, Bid > 0],
    AllSpritesBids = get_all_sprites_bid(Role),
    case check_has_bid(SpritesBids, AllSpritesBids) of
        ok ->
            check_save_sprites_by_plan(Rest, Role, Args);
        {false, Reason} ->
            {false, Reason}
    end;
check_save_sprites_by_plan([type | Rest], Role, Args = #{info := Info}) ->
    case check_same_type(Info) of
        ok ->
            check_save_sprites_by_plan(Rest, Role, Args);
        {false, Reason} ->
            {false, Reason}
    end;
check_save_sprites_by_plan([arena_champion | Rest], Role, Args = #{type := Type}) ->
    case Type =:= ?FORMATION_SYS_TYPE_ARENA_CHAMPION of
        true ->
            case sys_env:get(arena_champion_set_formation) == ?true andalso sys_env:get(arena_cluster_champion_set_formation) == ?true of
                true ->
                    check_save_sprites_by_plan(Rest, Role, Args);
                _ ->
                    {false, ?T("当前状态不能更新阵法")}
            end;
        _ ->
            check_save_sprites_by_plan(Rest, Role, Args)
    end;
check_save_sprites_by_plan(_Rest, _Role, _Args) ->
    {false, ?T("参数错误")}.

%%得到玩家全部的精灵bid 可重复
get_all_sprites_bid(#role{m_sprite_tree = #m_sprite_tree{sprites = Sprites}, p_bag = #package{items = Items}}) ->
    TreeBids = [TreeBid || {_TreePos, TreeBid} <- Sprites, TreeBid > 0],
    AllSpritesBids = lists:flatten([make_same_bid(PackBid, Quantity, []) || #item{base_id = PackBid, type = ?item_type_sprite, quantity = Quantity} <- Items]) ++ TreeBids,
    AllSpritesBids.

%%得到玩家全部的这个bid的精灵 可重复
get_all_sprites_bid(#role{m_sprite_tree = #m_sprite_tree{sprites = Sprites}, p_bag = #package{items = Items}}, Bid) ->
    TreeBids = [TreeBid || {_TreePos, TreeBid} <- Sprites, TreeBid =:= Bid],
    AllSpritesBids = lists:flatten([make_same_bid(PackBid, Quantity, []) || #item{base_id = PackBid, type = ?item_type_sprite, quantity = Quantity} <- Items, PackBid =:= Bid]) ++ TreeBids,
    AllSpritesBids.

%%复制相同的bid
make_same_bid(_Bid, Quantity, BidList) when Quantity < 1->
    BidList;
make_same_bid(Bid, Quantity, BidList) ->
    make_same_bid(Bid, Quantity - 1, [Bid | BidList]).

%%删除多队伍的情况其他队伍的精灵 前提是本队伍的精灵是不用删除的
delete_same_team_sprites(Type, Team, Role = #role{m_sprite_tree = SpriteTree = #m_sprite_tree{formation_list = FormationList}}) ->
    case lists:keyfind(Type, #formation_sprite.type, FormationList) of
        FormationSprite = #formation_sprite{team_list = TeamList} when length(TeamList) > 1 ->
            ThisTeam = #team_sprite{team_sprites = TeamSprites} = lists:keyfind(Team, #team_sprite.team, TeamList),
            TeamSpritesBids = [Bid || {_Pos, Bid} <- TeamSprites, Bid > 0],
            AllSpritesBids = get_all_sprites_bid(Role),
            %%除了本队以后玩家剩下的精灵
            LastSpritesBids = AllSpritesBids -- TeamSpritesBids,
            LastTeamList = lists:keysort(#team_sprite.team, [LastTeam || LastTeam = #team_sprite{team = DataTeam} <- TeamList, DataTeam =/= Team]),
            %%减去其他队伍里多出来的精灵
            NewTeamList = [ThisTeam | do_delete_same_team_sprites(LastTeamList, LastSpritesBids, [])],
            NewFormationSprite = FormationSprite#formation_sprite{team_list = NewTeamList},
            NewFormationList = lists:keyreplace(Type, #formation_sprite.type, FormationList, NewFormationSprite),
            NewSpriteTree = SpriteTree#m_sprite_tree{formation_list = NewFormationList},
            NewRole = Role#role{m_sprite_tree = NewSpriteTree},
            NewRole;
        #formation_sprite{} ->
            Role;
        _ ->
            ?ERR("玩家~ts id~w 请求精灵阵法类型错误 ~w",[Role#role.name, Role#role.id, Type]),
            Role
    end.

%%执行减去精灵
do_delete_same_team_sprites([], _SpritesBids, TeamList) ->
    TeamList;
do_delete_same_team_sprites([TeamSprite = #team_sprite{team_sprites = TeamSprites, plan_id = PlanId} | Rest], SpritesBids, TeamList) ->
    {NewTeamSprites, NewSpritesBids, NewPlanId} = do_delete_same_team_sprites1(TeamSprites, SpritesBids, [], PlanId),
    NewTeamSprite = TeamSprite#team_sprite{team_sprites = NewTeamSprites, plan_id = NewPlanId},
    do_delete_same_team_sprites(Rest, NewSpritesBids, [NewTeamSprite | TeamList]).

%%执行减去精灵
do_delete_same_team_sprites1([], SpritesBids, TeamSprites, PlanId) ->
    {TeamSprites, SpritesBids, PlanId};
do_delete_same_team_sprites1([{Pos, Bid} | Rest], SpritesBids, TeamSprites, PlanId) ->
    case Bid > 0 of
        true ->
            case lists:member(Bid, SpritesBids) of
                true ->
                    NewSpritesBids = lists:delete(Bid, SpritesBids),
                    do_delete_same_team_sprites1(Rest, NewSpritesBids, [{Pos, Bid} | TeamSprites], PlanId);
                _ ->
                    do_delete_same_team_sprites1(Rest, SpritesBids, [{Pos, 0} | TeamSprites], 0)
            end;
        _ ->
            do_delete_same_team_sprites1(Rest, SpritesBids, [{Pos, Bid} | TeamSprites], PlanId)
    end.

%%整理阵法的精灵
clear_up_formation([], _AllBids, FormationList) ->
    FormationList;
clear_up_formation([FormationSprite = #formation_sprite{team_list = TeamList} | Rest], AllBids, FormationList) ->
    SortTeamList = lists:keysort(#team_sprite.team, TeamList),
    NewTeamList = do_delete_same_team_sprites(SortTeamList, AllBids, []),
    NewFormationSprite = FormationSprite#formation_sprite{team_list = NewTeamList},
    clear_up_formation(Rest, AllBids, [NewFormationSprite | FormationList]).

%%整理方案的精灵
clear_up_plan([], _AllBids, PlanList) ->
    PlanList;
clear_up_plan([SpritePlan = #sprite_plan{plan_sprites = PlanSprites} | Rest], AllBids, PlanList) ->
    NewPlanSprites = do_clear_up_plan(PlanSprites, AllBids, []),
    NewSpritePlan = SpritePlan#sprite_plan{plan_sprites = NewPlanSprites},
    clear_up_plan(Rest, AllBids, [NewSpritePlan | PlanList]).

%%整理方案的精灵
do_clear_up_plan([], _AllBids, PlanSprites) ->
    PlanSprites;
do_clear_up_plan([{Pos, Bid} | Rest], AllBids, PlanSprites) ->
    case Bid > 0 of
        true ->
            case lists:member(Bid, AllBids) of
                true ->
                    NewAllBids = lists:delete(Bid, AllBids),
                    do_clear_up_plan(Rest, NewAllBids, [{Pos, Bid} | PlanSprites]);
                _ ->
                    do_clear_up_plan(Rest, AllBids, [{Pos, 0} | PlanSprites])
            end;
        _ ->
            do_clear_up_plan(Rest, AllBids, [{Pos, Bid} | PlanSprites])
    end.

%%判断是否有物品是精灵
is_sprite([]) ->
    false;
is_sprite([{_Id, Bid, _Num} | Rest]) ->
    case item_data:get(Bid) of
        #item_base{type = ?item_type_sprite} ->
            true;
        _ ->
            is_sprite(Rest)
    end.

%%执行初始化精灵方案
do_init_plan_list([], PlanList) ->
    PlanList;
do_init_plan_list([{Id, Name, ?true} | Rest], PlanList) ->
    Plan = #sprite_plan{id = Id, name = Name},
    do_init_plan_list(Rest, [Plan | PlanList]);
do_init_plan_list([_One | Rest], PlanList) ->
    do_init_plan_list(Rest, PlanList).

%%清除用该方案的阵法的方案id
clear_plan_id([], _Id, FormationList) ->
    FormationList;
clear_plan_id([FormationSprite = #formation_sprite{team_list = TeamList} | Rest], Id, FormationList) ->
    NewTeamList = clear_plan_id1(TeamList, Id, []),
    NewFormationSprite = FormationSprite#formation_sprite{team_list = NewTeamList},
    clear_plan_id(Rest, Id, [NewFormationSprite | FormationList]).

%%清除用该方案的阵法的方案id
clear_plan_id1([], _Id, TeamList) ->
    TeamList;
clear_plan_id1([TeamSprite = #team_sprite{plan_id = Id} | Rest], Id, TeamList) ->
    NewTeamSprite = TeamSprite#team_sprite{plan_id = 0},
    clear_plan_id1(Rest, Id, [NewTeamSprite | TeamList]);
clear_plan_id1([TeamSprite | Rest], Id, TeamList) ->
    clear_plan_id1(Rest, Id, [TeamSprite | TeamList]).

%%检查购买方案
check_buy_plan([], _Role, #{name := Name, loss := Loss}) ->
    {ok, Name, Loss};
check_buy_plan([id | Rest], Role = #role{m_sprite_tree = #m_sprite_tree{plan_list = PlanList}}, Args = #{id := Id}) ->
    case lists:keyfind(Id, #sprite_plan.id, PlanList) of
        #sprite_plan{} ->
            {false, ?T("你已经拥有该方案了")};
        _ ->
            check_buy_plan(Rest, Role, Args)
    end;
check_buy_plan([loss | Rest], Role, Args = #{id := Id}) ->
    case sprite_data:get_sprite_plan(Id) of
        {Name, Loss} ->
            check_buy_plan(Rest, Role, Args#{name => Name, loss => Loss});
        _ ->
            {false, ?T("没有该方案可以购买")}
    end;
check_buy_plan(_Rest, _Role, _Args ) ->
    {false, ?T("参数错误")}.

%%保存使用方案的阵容
save_team_plan_id(FormationList, Type, Team, Id) ->
    case lists:keyfind(Type, #formation_sprite.type, FormationList) of
        FormationSprite = #formation_sprite{team_list = TeamList} ->
            case lists:keyfind(Team, #team_sprite.team, TeamList) of
                TeamSprite = #team_sprite{} ->
                    NewTeamSprite = TeamSprite#team_sprite{plan_id = Id},
                    NewTeamList = lists:keyreplace(Team, #team_sprite.team, TeamList, NewTeamSprite),
                    NewFormationSprite = FormationSprite#formation_sprite{team_list = NewTeamList},
                    NewFormationList = lists:keyreplace(Type, #formation_sprite.type, FormationList, NewFormationSprite),
                    NewFormationList;
                _ ->
                    FormationList
            end;
        _ ->
            FormationList
    end.

%%检查阵容的精灵是否比背包的多
check_formation_bid_num([], _LastNum, _Bid) ->
    ok;
check_formation_bid_num([#formation_sprite{team_list = TeamList, type = Type} | Rest], LastNum, Bid) ->
    AllTeamSprites = lists:flatten([TeamSprites || #team_sprite{team_sprites = TeamSprites} <- TeamList]),
    case length([PlanBid || {_Pos, PlanBid} <- AllTeamSprites, PlanBid =:= Bid]) > LastNum of
        true ->
            {false, Type};
        _ ->
            check_formation_bid_num(Rest, LastNum, Bid)
    end.


%%检查方案的精灵是否比背包的多
check_plan_bid_num([], _LastNum, _Bid) ->
    ok;
check_plan_bid_num([#sprite_plan{plan_sprites = PlanSprites, name = Name} | Rest], LastNum, Bid) ->
    case length([PlanBid || {_Pos, PlanBid} <- PlanSprites, PlanBid =:= Bid]) > LastNum of
        true ->
            {false, Name};
        _ ->
            check_plan_bid_num(Rest, LastNum, Bid)
    end.

%%检查是否有同类型的精灵
check_same_type([]) ->
    ok;
check_same_type([{_Pos, 0} | PosInfo]) ->
    check_same_type(PosInfo);
check_same_type([{_Pos, Id} | PosInfo]) ->
    SpriteType = sprite_data:get_sprite_type(Id),
    SpriteTypeLists = [sprite_data:get_sprite_type(IdT) || {_, IdT} <- PosInfo, IdT > 0],
    case lists:member(SpriteType, SpriteTypeLists) of
        true ->
            {false, ?T("上阵了同类型的精灵")};
        _ when is_integer(SpriteType) ->
            check_same_type(PosInfo);
        _ ->
            {false, ?T("没有该精灵的信息")}
    end;
check_same_type(_PosInfo) ->
    {false, ?T("参数错误")}.

%%执行古树上阵精灵时给各阵容中该位置是空的阵容上精灵
do_sprite_tree_set_sprites([], _Info, _AllSpritesBids, FormationList) ->
    FormationList;
do_sprite_tree_set_sprites([Formation = #formation_sprite{team_list = TeamList} | Rest], Info, AllSpritesBids, FormationList) ->
    case length(TeamList) =:= 1 of
        true ->
            NewTeamList = do_sprite_tree_set_sprites1(TeamList, Info, AllSpritesBids, []),
            NewFormation = Formation#formation_sprite{team_list = NewTeamList},
            do_sprite_tree_set_sprites(Rest, Info, AllSpritesBids, [NewFormation | FormationList]);
        _ ->
            OtherUseBids = get_other_team_sprites(TeamList, 1, []),
            RealSpritesBids = AllSpritesBids -- OtherUseBids,
            NewTeamList = do_sprite_tree_set_sprites1(TeamList, Info, RealSpritesBids, []),
            NewFormation = Formation#formation_sprite{team_list = NewTeamList},
            do_sprite_tree_set_sprites(Rest, Info, AllSpritesBids, [NewFormation | FormationList])
    end.

%%执行古树上阵精灵时给各阵容中该位置是空的阵容上精灵
do_sprite_tree_set_sprites1([], _Info, _AllSpritesBids, TeamList) ->
    TeamList;
do_sprite_tree_set_sprites1([TeamSprite = #team_sprite{team = 1, team_sprites = TeamSprites, plan_id = PlanId} | Rest], Info, AllSpritesBids, TeamList) ->
    SpriteTypeLists = [sprite_data:get_sprite_type(IdT) || {_, IdT} <- TeamSprites, IdT > 0],
    %%古树上精灵的情况  该队伍精灵的情况  玩家拥有的全部精灵Bid  该队伍精灵的类型  方案Id
    {NewTeamSprites, NewPlanId} = do_sprite_tree_set_sprites2(Info, TeamSprites, AllSpritesBids, SpriteTypeLists, PlanId),
    NewTeamSprite = TeamSprite#team_sprite{team_sprites = NewTeamSprites, plan_id = NewPlanId},
    do_sprite_tree_set_sprites1(Rest, Info, AllSpritesBids, [NewTeamSprite | TeamList]);
do_sprite_tree_set_sprites1([TeamSprite | Rest], Info, AllSpritesBids, TeamList) ->
    do_sprite_tree_set_sprites1(Rest, Info, AllSpritesBids, [TeamSprite | TeamList]).

%%执行古树上阵精灵时给各阵容中该位置是空的阵容上精灵
do_sprite_tree_set_sprites2([], TeamSprites, _AllSpritesBids, _SpriteTypeLists, PlanId) ->
    {TeamSprites, PlanId};
do_sprite_tree_set_sprites2([{Pos, Bid} | Rest], TeamSprites, AllSpritesBids, SpriteTypeLists, PlanId) when Bid > 0 ->
    case lists:keyfind(Pos, 1, TeamSprites) of
        %%阵法中该位置有精灵了
        {Pos, TeamPosBid} when TeamPosBid > 0 ->
            do_sprite_tree_set_sprites2(Rest, TeamSprites, AllSpritesBids, SpriteTypeLists, PlanId);
        %%阵法中该位置没有精灵
        _ ->
            case lists:member(Bid, AllSpritesBids) of
                true ->
                    SpriteType = sprite_data:get_sprite_type(Bid),
                    case lists:member(SpriteType, SpriteTypeLists) of
                        %%古树上阵的精灵和该阵法中其他的精灵类型不冲突
                        false ->
                            NewTeamSprites = lists:keystore(Pos, 1, TeamSprites, {Pos, Bid}),
                            do_sprite_tree_set_sprites2(Rest, NewTeamSprites, AllSpritesBids, SpriteTypeLists, 0);
                        _ ->
                            do_sprite_tree_set_sprites2(Rest, TeamSprites, AllSpritesBids, SpriteTypeLists, PlanId)
                    end;
                _ ->
                    do_sprite_tree_set_sprites2(Rest, TeamSprites, AllSpritesBids, SpriteTypeLists, PlanId)
            end
    end;
do_sprite_tree_set_sprites2([_One | Rest], TeamSprites, AllSpritesBids, SpriteTypeLists, PlanId) ->
    do_sprite_tree_set_sprites2(Rest, TeamSprites, AllSpritesBids, SpriteTypeLists, PlanId).

%% 初始化精灵布阵
do_init_formation_list([], _Sprites, FormationList) ->
    FormationList;
do_init_formation_list([Type | Rest], Sprites, FormationList) ->
    case sprite_data:get_sprite_type_team(Type) of
        TeamNum when is_integer(TeamNum) ->
            TeamList = do_init_formation_list1(1, TeamNum, Sprites, []),
            Formation = #formation_sprite{type = Type, team_list = TeamList},
            do_init_formation_list(Rest, Sprites, [Formation | FormationList]);
        _ ->
            Formation = #formation_sprite{type = Type, team_list = [#team_sprite{team = 1, plan_id = 0, team_sprites = Sprites}]},
            do_init_formation_list(Rest, Sprites, [Formation | FormationList])
    end.

%% 初始化精灵布阵
do_init_formation_list1(Now, TeamNum, _Sprites, TeamList) when Now > TeamNum ->
    TeamList;
do_init_formation_list1(Now = 1, TeamNum, Sprites, TeamList) ->
    do_init_formation_list1(Now + 1, TeamNum, Sprites, [#team_sprite{team = 1, plan_id = 0, team_sprites = Sprites} | TeamList]);
do_init_formation_list1(Now, TeamNum, Sprites, TeamList) ->
    NewSprites = [{Pos, 0} || {Pos, _Bid} <- Sprites],
    do_init_formation_list1(Now + 1, TeamNum, Sprites, [#team_sprite{team = Now, plan_id = 0, team_sprites = NewSprites} | TeamList]).

%% 登录时初始化新加的阵法类型
login_init([], FormationList, _Sprites) ->
    FormationList;
login_init([Type | Rest], FormationList, Sprites) ->
    case lists:keyfind(Type, #formation_sprite.type, FormationList) of
        #formation_sprite{} ->
            login_init(Rest, FormationList, Sprites);
        _ ->
            case sprite_data:get_sprite_type_team(Type) of
                TeamNum when is_integer(TeamNum) ->
                    TeamList = do_init_formation_list1(1, TeamNum, Sprites, []),
                    Formation = #formation_sprite{type = Type, team_list = TeamList},
                    login_init(Rest, [Formation | FormationList], Sprites);
                _ ->
                    Formation = #formation_sprite{type = Type, team_list = [#team_sprite{team = 1, plan_id = 0, team_sprites = Sprites}]},
                    login_init(Rest, [Formation | FormationList], Sprites)
            end
    end.

%%升星时替换阵容里的精灵
do_exchange_formation_list([], _Bid, _ExchangeBid, _AllHasBids, FormationList) ->
    FormationList;
do_exchange_formation_list([Formation = #formation_sprite{team_list = TeamList} | Rest], Bid, ExchangeBid, AllHasBids, FormationList) ->
    SortTeamList = lists:keysort(#team_sprite.team, TeamList),
    NewTeamList = do_exchange_formation_list1(SortTeamList, Bid, ExchangeBid, AllHasBids, ?false, []),
    NewFormation = Formation#formation_sprite{team_list = NewTeamList},
    do_exchange_formation_list(Rest, Bid, ExchangeBid, AllHasBids, [NewFormation | FormationList]).

%%升星时替换阵容里的精灵
do_exchange_formation_list1([], _Bid, _ExchangeBid, _AllHasBids, _Flag, TeamList) ->
    TeamList;
do_exchange_formation_list1([ThisTeam = #team_sprite{team_sprites = TeamSprites, plan_id = PlanId} | Rest], Bid, ExchangeBid, AllHasBids, Flag, TeamList) ->
    {NewAllHasBids, NewPlanId, NewFlag, NewTeamSprites} = do_exchange_formation_list2(TeamSprites, Bid, ExchangeBid, AllHasBids, PlanId, Flag, []),
    NewThisTeam = ThisTeam#team_sprite{team_sprites = NewTeamSprites, plan_id = NewPlanId},
    do_exchange_formation_list1(Rest, Bid, ExchangeBid, NewAllHasBids, NewFlag, [NewThisTeam | TeamList]).

%%升星时替换阵容里的精灵
do_exchange_formation_list2([], _Bid, _ExchangeBid, AllHasBids, PlanId, Flag, TeamSprites) ->
    {AllHasBids, PlanId, Flag, TeamSprites};
do_exchange_formation_list2([{Pos, 0} | Rest], Bid, ExchangeBid, AllHasBids, PlanId, Flag, TeamSprites) ->
    do_exchange_formation_list2(Rest, Bid, ExchangeBid, AllHasBids, PlanId, Flag, [{Pos, 0} | TeamSprites]);
do_exchange_formation_list2([{Pos, PosBid} | Rest], Bid, ExchangeBid, AllHasBids, PlanId, Flag, TeamSprites) ->
    case PosBid =:= Bid of
        %%该位置的精灵就是升星前的精灵
        true ->
            case Flag of
                %%该类型阵容没有替换过
                ?false ->
                    case lists:member(ExchangeBid, AllHasBids) of
                        true  ->
                            NewAllHasBids = lists:delete(ExchangeBid, AllHasBids),
                            do_exchange_formation_list2(Rest, Bid, ExchangeBid, NewAllHasBids, 0, ?true, [{Pos, ExchangeBid} | TeamSprites]);
                        %%正常不会走到这里 容错处理
                        _ ->
                            case lists:member(PosBid, AllHasBids) of
                                %%背包里还有升星前的精灵 则保留
                                true ->
                                    NewAllHasBids = lists:delete(PosBid, AllHasBids),
                                    do_exchange_formation_list2(Rest, Bid, ExchangeBid, NewAllHasBids, PlanId, Flag, [{Pos, PosBid} | TeamSprites]);
                                %%已经没有多余的精灵了 删除
                                _ ->
                                    do_exchange_formation_list2(Rest, Bid, ExchangeBid, AllHasBids, 0, Flag, [{Pos, 0} | TeamSprites])
                            end
                    end;
                %%该类型阵容已经替换过
                _ ->
                    case lists:member(PosBid, AllHasBids) of
                        %%背包里还有该精灵 则保留
                        true ->
                            NewAllHasBids = lists:delete(PosBid, AllHasBids),
                            do_exchange_formation_list2(Rest, Bid, ExchangeBid, NewAllHasBids, PlanId, Flag, [{Pos, PosBid} | TeamSprites]);
                        %%已经没有多余的精灵了 删除
                        _ ->
                            do_exchange_formation_list2(Rest, Bid, ExchangeBid, AllHasBids, 0, Flag, [{Pos, 0} | TeamSprites])
                    end
            end;
        %%该位置不是升星前的英雄
        _ ->
            case lists:member(PosBid, AllHasBids) of
                %%背包里还有该精灵 则保留
                true ->
                    NewAllHasBids = lists:delete(PosBid, AllHasBids),
                    do_exchange_formation_list2(Rest, Bid, ExchangeBid, NewAllHasBids, PlanId, Flag, [{Pos, PosBid} | TeamSprites]);
                %%已经没有多余的精灵了 删除
                _ ->
                    do_exchange_formation_list2(Rest, Bid, ExchangeBid, AllHasBids, 0, Flag, [{Pos, 0} | TeamSprites])
            end
    end.

%%升星时替换方案里的精灵
do_exchange_plan([], _Bid, _ExchangeBid, _AllHasBids, PlanList) ->
    PlanList;
do_exchange_plan([SpritePlan = #sprite_plan{plan_sprites = PlanSprites} | Rest], Bid, ExchangeBid, AllHasBids, PlanList) ->
    NewPlanSprites = do_exchange_plan1(PlanSprites, Bid, ExchangeBid, AllHasBids, []),
    NewSpritePlan = SpritePlan#sprite_plan{plan_sprites = NewPlanSprites},
    do_exchange_plan(Rest, Bid, ExchangeBid, AllHasBids, [NewSpritePlan | PlanList]).

%%升星时替换方案里的精灵
do_exchange_plan1([], _Bid, _ExchangeBid, _AllHasBids, PlanSprites) ->
    PlanSprites;
do_exchange_plan1([{Pos, 0} | Rest], Bid, ExchangeBid, AllHasBids, PlanSprites) ->
    do_exchange_plan1(Rest, Bid, ExchangeBid, AllHasBids, [{Pos, 0} | PlanSprites]);
do_exchange_plan1([{Pos, PosBid} | Rest], Bid, ExchangeBid, AllHasBids, PlanSprites) ->
    case PosBid =:= Bid of
        %%该位置的精灵就是升星前的精灵
        true ->
            case lists:member(ExchangeBid, AllHasBids) of
                true  ->
                    NewAllHasBids = lists:delete(ExchangeBid, AllHasBids),
                    do_exchange_plan1(Rest, Bid, ExchangeBid, NewAllHasBids, [{Pos, ExchangeBid} | PlanSprites]);
                %%正常不会走到这里 容错处理
                _ ->
                    case lists:member(PosBid, AllHasBids) of
                        %%背包里还有升星前的精灵 则保留
                        true ->
                            NewAllHasBids = lists:delete(PosBid, AllHasBids),
                            do_exchange_plan1(Rest, Bid, ExchangeBid, NewAllHasBids, [{Pos, PosBid} | PlanSprites]);
                        %%已经没有多余的精灵了 删除
                        _ ->
                            do_exchange_plan1(Rest, Bid, ExchangeBid, AllHasBids, [{Pos, 0} | PlanSprites])
                    end
            end;
        %%该位置不是升星前的英雄
        _ ->
            case lists:member(PosBid, AllHasBids) of
                %%背包里还有升星前的精灵 则保留
                true ->
                    NewAllHasBids = lists:delete(PosBid, AllHasBids),
                    do_exchange_plan1(Rest, Bid, ExchangeBid, NewAllHasBids, [{Pos, PosBid} | PlanSprites]);
                %%已经没有多余的精灵了 删除
                _ ->
                    do_exchange_plan1(Rest, Bid, ExchangeBid, AllHasBids, [{Pos, 0} | PlanSprites])
            end
    end.

%% 古树增加格子时 阵容和方案也增加格子
do_add_pos(_AllPos, [], PlanList, FormationList) ->
    {PlanList, FormationList};
do_add_pos(AllPos, [SpritePlan = #sprite_plan{plan_sprites = Sprites} | Rest], PlanList, FormationList) ->
    Fun = fun(Pos, Acc) ->
        case lists:keymember(Pos, 1, Acc) of
            true -> Acc;
            _ -> [{Pos, 0} | Acc]
        end
          end,
    NSprites = lists:foldl(Fun, Sprites, AllPos),
    NewSpritePlan = SpritePlan#sprite_plan{plan_sprites = NSprites},
    do_add_pos(AllPos, Rest, [NewSpritePlan | PlanList], FormationList);
do_add_pos(AllPos, [Formation = #formation_sprite{team_list = TeamList} | Rest], PlanList, FormationList) ->
    NewTeamList = do_add_pos1(AllPos, TeamList, []),
    NewFormation = Formation#formation_sprite{team_list = NewTeamList},
    do_add_pos(AllPos, Rest, PlanList, [NewFormation | FormationList]).

%% 古树增加格子时 阵容和方案也增加格子
do_add_pos1(_AllPos, [], TeamList) ->
    TeamList;
do_add_pos1(AllPos, [TeamSprite = #team_sprite{team_sprites = Sprites} | Rest], TeamList) ->
    Fun = fun(Pos, Acc) ->
        case lists:keymember(Pos, 1, Acc) of
            true -> Acc;
            _ -> [{Pos, 0} | Acc]
        end
          end,
    NSprites = lists:foldl(Fun, Sprites, AllPos),
    NewTeamSprite = TeamSprite#team_sprite{team_sprites = NSprites},
    do_add_pos1(AllPos, Rest, [NewTeamSprite | TeamList]).

%%保存阵容特殊数据
save_other_type_information(?FORMATION_SYS_TYPE_ARENA_CHAMPION, Role) ->
    case role_robot:sync_role(Role) of
        {ok, Robot} ->
            arena_champion_mgr:sync_role(Role, power),
            arena_champion_mgr:update_combat_fighter(Robot),
            arena_cluster_champion_mgr:sync_role(Role, power);
        _ ->
            skip
    end;
save_other_type_information(?FORMATION_SYS_TYPE_ARENA_TEAM, Role) ->
    arena_team_member:update_member(Role, sprite);
save_other_type_information(_Type, _Role) ->
    skip.