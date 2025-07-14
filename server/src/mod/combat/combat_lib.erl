%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2016, <COMPANY>
%%% @doc  战斗接口
%%%
%%% @end
%%% Created : 22. 十二月 2016 15:25
%%%-------------------------------------------------------------------
-module(combat_lib).
-export([
    start_mon_combat/2
    ,start_mon_combat/3
    ,start_mon_combat/4
    ,add_base_attr/2
    ,gen_fight_objects/2
    ,to_fight_object/2
    ,is_leader/1
    ,start_combat/4
    ,start_combat/5
    ,start_pk/5
    ,start_pk_with_myself/2
    ,can_start_pk/1
    ,convert_data/1
    ,combat_pid/2
    ,in_type_combat/2
    ,skip_combat/1
    ,init_fight_object_hp/2
    ,push_combat_type/1
]).

-include("combat.hrl").
-include("unit.hrl").
-include("role.hrl").
-include("attr.hrl").
-include("gain.hrl").
-include("assets.hrl").
-include("formation.hrl").
-include("friend.hrl").
-include("trigger.hrl").
-include("partner.hrl").
-include("vip.hrl").

convert_data(FightObjects) ->
    [convert_data_(FO) || FO <- FightObjects].


convert_data_(FO) when is_record(FO, fight_object)->
    FO#fight_object{active_skills = skill_lib:convert_data(FO#fight_object.active_skills)
                    ,passive_skills = skill_lib:convert_data(FO#fight_object.passive_skills)
    };
convert_data_(FO) ->
    Init = #fight_object{},
    Size = tuple_size(Init),
    case tuple_size(FO) of
        S when Size > S ->
            FO1 = erlang:append_element(FO, element(S + 1, Init)),
            convert_data_(FO1);
        _ ->
            throw("error")
    end.

%% 测试用，默认用剧情副本
start_mon_combat(Role, Unit) ->
    do_start_mon_combat(Role, ?COMBAT_TYPE_TEST, Unit, #{}).

start_mon_combat(Role, Unit, Args) ->
    do_start_mon_combat(Role, ?COMBAT_TYPE_TEST, Unit, Args).

start_mon_combat(Role, CombatType, Unit, Args) ->
    do_start_mon_combat(Role, CombatType, Unit, Args).


%% @doc 战斗参数接口
%% ArgMaps = #{
%%          % apply(M, F, [Role, ?COMBAT_RESULT_WIN | ?COMBAT_RESULT_LOSE, #combat{} | A])  -> {ok, NewRole} | {ok, NewRole, Reward::[]}
%%          % Reward :: [{1, 100},{2,100},{3,100},{4,100},{10001,1 | 0, 5}]  奖励包括资产和道具
%%
%%          on_role_combat_end => {M, F, A}      %% 打完战斗在role进程回调,
%% }


do_start_mon_combat(#role{combat_pid = Pid}, _CombatType, _MonId, _Args) when is_pid(Pid) ->
    {false, ?T("战斗中，不能再战斗")};
do_start_mon_combat(Role, CombatType, MonId, ArgMaps) when is_integer(MonId) ->
    {ok, Unit} = unit_convert:to(unit, MonId),
    do_start_mon_combat(Role, CombatType, Unit, ArgMaps);
do_start_mon_combat(Role = #role{combat_replay_pid = 0, lev = Lev}, CombatType, #unit{id = UnitId, pid = UnitPid, base_id = BaseId, name = TargetName}, ArgMaps) ->
    case combat_pid(Role, CombatType) of 
        {_, _} ->
            {false, ?T("相关类型战斗正在进行中")};
        false ->
            {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
            case gen_fight_objects(Role, FightPos) of
                [] ->
                    ?INFO("gen fight object error ~w",[FightPos]),
                    {false, ?T("阵容有问题")};
                AttackList0 ->
                    case unit_monster:gen_fight_objects(Lev,BaseId) of
                        [] -> {false, ?T("怪物配置有问题")};
                        [_ | _] = DefendList0 ->
                            ArgsAttrs = maps:get(atk_add_attr, ArgMaps, []),
                            DefAddAttrs = maps:get(def_add_attr, ArgMaps, []),
                            [B | _] = DefendList = [[add_base_attr(FO, DefAddAttrs) || FO <- Def] || Def <- DefendList0],
                            dungeon:push_buff(Role),
                            DunAttrs = dungeon:buff_attr(Role),
                            AddAttrs = ArgsAttrs ++ DunAttrs,
                            AttackList1 = [add_base_attr(FO, AddAttrs) || FO <- AttackList0],
                            AttackList = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
                            CombatRoles = case maps:get(combat_role, ArgMaps, []) of 
                                 [] -> 
                                    {ok, CombatRole0} = role_convert:do(combat_role, Role),
                                    [CombatRole0];
                                 CombatRoleL -> CombatRoleL 
                            end,
                            ExtArgs = maps:get(ext_args, ArgMaps, []),
                            CombatMap = unit_data:get_combat_map(BaseId),
                            #unit_data{formation = {BFormationType, BFormationLev}} = unit_data:get(BaseId),
                            Combat0 = convert_combat(CombatType, ArgMaps),
                            Combat = Combat0#combat{
                                        attack_list = AttackList
                                        ,defend_list = B
                                        ,formation = [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                                        ,ext_args = [{unit, {UnitId,UnitPid,BaseId}} | ExtArgs]
                                        ,multi_wave_defend = DefendList
                                        ,combat_roles = CombatRoles
                                        ,combat_map = CombatMap
                                        ,combat_drama = combat_drama:to(Role)
                                        ,target_role_name = TargetName
                                       },
                            Result = combat:start(Combat),
                            start_combat_result(Role, Result, Combat)
                    end
            end 
    end;
do_start_mon_combat(_Role, _CombatType, _Unit, _Args) ->
    {false, ?T("战斗中，不能再战斗")}.

%% @doc 发起战斗
start_combat(Role, CombatType, AtkGroup, DefdGroup) ->
    start_combat(Role, CombatType, AtkGroup, DefdGroup, #{}).
start_combat(_Role, _CombatType, _AtkGroup, [], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}, #fight_object{object_type = ?FIGHT_TYPE_SPRITE}], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [[] | _], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [[#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}] | _], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [[#fight_object{object_type = ?FIGHT_TYPE_SPRITE}] | _], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [[#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}] | _], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, _AtkGroup, [[#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}, #fight_object{object_type = ?FIGHT_TYPE_SPRITE}] | _], _Args) ->
    {false, ?T("没有战斗对手，无法发起战斗")};
start_combat(_Role, _CombatType, [], _DefdGroup, _Args) ->
    {false, ?T("没有战斗发起者，无法发起战斗")};
start_combat(#role{combat_pid = Pid}, CombatType, _AtkGroup, _DefdGroup, _Args)
    when is_pid(Pid) andalso CombatType =/= ?COMBAT_TYPE_ARENA_ELITE andalso CombatType =/= ?COMBAT_TYPE_ARENA_ELITE_KING andalso CombatType =/= ?COMBAT_TYPE_ARENA_CLUSTER
    andalso CombatType =/= ?COMBAT_TYPE_TOWER andalso CombatType =/= ?COMBAT_TYPE_ARENA_TEAM andalso CombatType =/= ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM andalso CombatType =/= ?COMBAT_TYPE_PRACTISE_TOWER ->
    {false, ?T("战斗中，不能再战斗")};
start_combat(#role{combat_replay_pid = Pid}, CombatType, _AtkGroup, _DefdGroup, _Args)
    when is_pid(Pid) andalso CombatType =/= ?COMBAT_TYPE_ARENA_ELITE andalso CombatType =/= ?COMBAT_TYPE_ARENA_ELITE_KING andalso CombatType =/= ?COMBAT_TYPE_ARENA_CLUSTER
    andalso CombatType =/= ?COMBAT_TYPE_TOWER andalso CombatType =/= ?COMBAT_TYPE_ARENA_TEAM andalso CombatType =/= ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM andalso CombatType =/= ?COMBAT_TYPE_PRACTISE_TOWER ->
    {false, ?T("观看录像中，不能再战斗")};
start_combat(Role = #role{}, CombatType, AtkGroup, DefdGroup = [FirstWave | _], Args) ->
    case combat_pid(Role, CombatType) of 
        {_, _} ->
            {false, ?T("相关类型战斗正在进行中")};
        false ->
            {ok, CombatRole0} = role_convert:do(combat_role, Role),
            CombatRole = maps:get(combat_role, Args, CombatRole0),

            %% 英雄试用需要传攻击方名字
            ActorName = maps:get(actor_role_name, Args, CombatRole#combat_role.name),

            Combat0 = convert_combat(CombatType, Args),
            Combat = Combat0#combat{
                        attack_list = AtkGroup
                        , defend_list = FirstWave
                        , multi_wave_defend = DefdGroup
                        , combat_roles = [CombatRole#combat_role{name = ActorName}]
                        , combat_drama = combat_drama:to(Role)
                       },
            Result = combat:start(Combat),
            start_combat_result(Role, Result, Combat) 
    end.

%% 转换战斗数据
convert_combat(CombatType, Args) ->
    #combat{
        type = CombatType
       , formation = maps:get(formation, Args, [])
       , ext_args = maps:get(ext_args, Args, [])
       , on_role_combat_end = maps:get(on_role_combat_end, Args, undefined)
       , on_combat_end = maps:get(on_combat_end, Args, undefined)
       , combat_map = maps:get(combat_map, Args, 0)
       , target_role_name = maps:get(target_role_name, Args, <<>>)
       , total_wave = maps:get(total_wave, Args, undefined)
       , wave = maps:get(wave, Args, 1)
       , is_combat_end = maps:get(is_combat_end, Args, {combat_util, is_combat_end, []})
       , is_robot = maps:get(is_robot, Args, 0)
       , select_buff_callback = maps:get(select_buff_callback, Args, undefined)
       , terminate_func = maps:get(terminate_func, Args, undefined)
       , attack_power = maps:get(attack_power, Args, 0)
       , defend_power = maps:get(defend_power, Args, 0)
       , replay_info = maps:get(replay_info, Args, undefined)
       , other_arge = maps:get(other_arge, Args, [])
      }.

%% @doc 发起段位赛
-spec start_pk(non_neg_integer(), [#fight_object{}], [#fight_object{}], [#combat_role{}], map()) ->
    {ok, pid()} | ignore | {error, Reason :: term()}.
start_pk(_CombatType, [], _DefdGroup, _CombatRoles, _Args) ->
    {false, ?T("进攻目标不能为空")};
start_pk(_CombatType, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}], _DefdGroup, _CombatRoles, _Args) ->
    {false, ?T("进攻目标不能为空")};
start_pk(_CombatType, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}], _DefdGroup, _CombatRoles, _Args) ->
    {false, ?T("进攻目标不能为空")};
start_pk(_CombatType, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}], _DefdGroup, _CombatRoles, _Args) ->
    {false, ?T("进攻目标不能为空")};
start_pk(_CombatType, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}, #fight_object{object_type = ?FIGHT_TYPE_SPRITE}], _DefdGroup, _CombatRoles, _Args) ->
    {false, ?T("进攻目标不能为空")};
start_pk(_CombatType, _AtkGroup, [], _CombatRoles, _Args) ->
    {false, ?T("防守目标不能为空")};
start_pk(_CombatType, _AtkGroup, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}], _CombatRoles, _Args) ->
    {false, ?T("防守目标不能为空")};
start_pk(_CombatType, _AtkGroup, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}], _CombatRoles, _Args) ->
    {false, ?T("防守目标不能为空")};
start_pk(_CombatType, _AtkGroup, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}], _CombatRoles, _Args) ->
    {false, ?T("防守目标不能为空")};
start_pk(_CombatType, _AtkGroup, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}, #fight_object{object_type = ?FIGHT_TYPE_SPRITE}], _CombatRoles, _Args) ->
    {false, ?T("防守目标不能为空")};
start_pk(CombatType, AtkGroup, DefGroup, CombatRoles, Args) ->
    Combat0 = convert_combat(CombatType, Args),
    Combat = Combat0#combat{
        attack_list = AtkGroup
        ,defend_list = DefGroup
        ,type = CombatType
        ,combat_roles = CombatRoles
    },
    combat:start(Combat).

%% @doc 打自己
start_pk_with_myself(Role, CombatType) ->
    {FormationType, FormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
    case gen_fight_objects(Role, FightPos) of
        [] -> pass;
        AttackObjects0 ->
            AttackObjects = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackObjects0,
            {ok, CombatRole} = role_convert:do(combat_role, Role),
            DefObjects = [FO#fight_object{master_id = {0, <<>>}, master_pid = none, owner_id = {0, <<>>}} ||FO <- AttackObjects],
            Combat = #combat{
                attack_list = AttackObjects
                , defend_list = DefObjects
                , type = CombatType
                , ext_args = []
                , combat_roles = [CombatRole]
                , combat_map = 20001
                , formation = [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, FormationType, FormationLev}]
            },
            combat:start(Combat)
    end.

%% @doc 能否发起切磋
can_start_pk(_Role) ->
    true.

%% @doc 发起战斗结果处理
start_combat_result(Role = #role{pid = RolePid}, {ok, Pid}, Combat = #combat{type = Type}) ->
    FrdId = case get_atk_friend(Role, Combat) of
                {ok, AtkFrdId} -> AtkFrdId;
                _ -> undefined
            end,
    role_trigger:async_fire(RolePid, #evt_combat_start{fid = FrdId, type = Type}),
    {ok, Pid};
start_combat_result(_Role, _Result, _Combat) ->
    ?ERR("combat:start, err=~w", [_Result]),
    {false, ?T("发起战斗失败")}.


%% @doc 获取参战好友
get_atk_friend(#role{m_friend = #m_friend{list = List}, id = Rid, name = Name}, #combat{attack_list = AtkGroup, type = Type}) ->
    FrdList = [Obj || Obj = #fight_object{master_id = MasterId, object_type = ObjectType} <- AtkGroup, MasterId =/= Rid andalso ObjectType =/= ?FIGHT_TYPE_HALLOWS andalso ObjectType =/= ?FIGHT_TYPE_SPRITE],
    case FrdList of
        [] -> ok;
        _ when Type == ?COMBAT_TYPE_ARENA_TEAM ->
            false;
        _ when Type == ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM ->
            false;
        _ when Type == ?COMBAT_TYPE_TRAINING_CAMP ->
            false;
        _ when Type == ?COMBAT_TYPE_SECRET_DUN ->
            false;
        _ when Type == ?COMBAT_TYPE_PLANES ->
            false;
        [Obj = #fight_object{master_id = MasterId}] -> % 只能有一个好友的伙伴协同参战
            case lists:keyfind(MasterId, #friend_tmp.fid, List) of
                #friend_tmp{} ->
                    {ok, MasterId};
                _ ->
                    ?ERR("[~ts]发起战斗[Type:~w]的参展者含有非好友的伙伴:~w", [Name, Type, Obj]),
                    false
            end;
        _ ->
            ?ERR("[~ts]发起战斗[Type:~w]的非自身的参战者多余1个:~w", [Name, Type, FrdList]),
            false
    end.

%% @doc fight_object的base_attr加属性，整个战斗过程都有效
-spec add_base_attr(#fight_object{}, [] | function()) -> #fight_object{}.
add_base_attr(FO, []) -> FO;
add_base_attr(FO, Fun) when is_function(Fun) -> Fun(FO);
add_base_attr(FO = #fight_object{base_attr = BaseAttr, hp = Hp1, hp_max = HpMax1}, AttrAdded) ->
    ?DEBUG("add_base_attr====> AttrAdded==~w", [AttrAdded]),
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(AttrAdded, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    RatioAttr = attr_data:mix_attr_and_ratio(BaseAttr, Ratio),
    Attr1 = attr_data:mix_attr_and_attr(BaseAttr, RatioAttr),
    Attr2 = #attr{hp_max = HpMax} = attr_data:mix_attr_and_attr(Attr1, AttrAdd),
    ?DEBUG("attr== ~w ==> ~w  ~w", [BaseAttr, Attr2, AttrAdded]),
    FO#fight_object{base_attr = Attr2, fight_attr = Attr2, hp = util:ceil(HpMax * Hp1 / HpMax1), hp_max = HpMax}.

%% @doc 血量初始处理
-spec init_fight_object_hp(list(), list()) -> list().
init_fight_object_hp(FOList = [FO1 | _], HpList) ->
    Fun = fun(FO = #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}) ->
                {true, FO};
              (FO = #fight_object{object_type = ?FIGHT_TYPE_SPRITE}) ->
                  {true, FO};
              (FO = #fight_object{object_type = ?FIGHT_TYPE_SYS}) ->
                  {true, FO};
              (FO = #fight_object{object_id = Id, hp_max = HpMax}) ->
                  case lists:keyfind(Id, 1, HpList) of 
                      {_, 0} -> false;
                      {Id, HpPer} ->
                          {true, FO#fight_object{hp = round(HpPer * HpMax / 100)}};
                      _ ->
                          {true, FO} 
                  end
          end,
    case lists:filtermap(Fun, FOList) of 
        [] -> [FO1#fight_object{hp = 1}];
        NewFOList -> NewFOList 
    end;
init_fight_object_hp(FOList, _HpList) ->
    FOList.

%%%%%%%%..........................................................

-spec gen_fight_objects(#role{}, [#formation_fight_info{}]) -> [#fight_object{}].

gen_fight_objects(Role, PosInfo) when is_record(Role, role) ->
    lists:filtermap(fun(FF) -> to_fight_object(FF, Role) end, PosInfo).

to_fight_object(#formation_fight_info{id = 0}, _Role) -> false;
to_fight_object(#formation_fight_info{id = PartnerId, fight_pos = FightPos, pos = Pos}, Role = #role{}) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false -> false;
        Partner ->
            FO1 = partner_lib:gen_fight_object(Role, Partner, is_leader(Pos)),
            {true, FO1#fight_object{pos = FightPos}}
    end.

is_leader(1) -> true;
is_leader(_) -> false.

%% @doc 是否在指定类型战斗中
-spec in_type_combat(#role{}, pos_integer()) -> true | false.
in_type_combat(Role, CombatType) ->
    case combat_pid(Role, CombatType) of 
        false -> false;
        {_, Pid} -> util:is_process_alive(Pid)
    end.

%% @doc 获取角色指定类型战斗信息
-spec combat_pid(#role{}, CombatType::pos_integer()) -> {pos_integer(), pid()} | false.
combat_pid(Role, ?COMBAT_TYPE_WORLD_BOSS) ->
    combat_pid(Role, ?COMBAT_TYPE_BOSS);
combat_pid(#role{combat_type_list = CombatTypeList}, ?COMBAT_TYPE_BOSS) ->
    case [I || I <- CombatTypeList, lists:member(element(1,I), [?COMBAT_TYPE_BOSS, ?COMBAT_TYPE_WORLD_BOSS])] of 
        [] -> false;
        [I] -> I
    end;
combat_pid(Role, ?COMBAT_TYPE_ARENA_ELITE) ->
    combat_pid(Role, ?COMBAT_TYPE_ARENA_ELITE_KING);
combat_pid(Role, ?COMBAT_TYPE_HOLIDAY_TERM_BEGINS_ORDER) ->
    combat_pid(Role, ?COMBAT_TYPE_HOLIDAY_TERM_BEGINS_BOSS);
combat_pid(#role{combat_type_list = CombatTypeList}, ?COMBAT_TYPE_ARENA_ELITE_KING) ->
    case [I || I <- CombatTypeList, lists:member(element(1,I), [?COMBAT_TYPE_ARENA_ELITE, ?COMBAT_TYPE_ARENA_ELITE_KING])] of
        [] -> false;
        [I] -> I
    end;
combat_pid(#role{combat_type_list = CombatTypeList}, CombatType) ->
    lists:keyfind(CombatType, 1, CombatTypeList).

%% @doc 跳过战斗处理
-spec skip_combat(#role{}) -> ok | {false, binary()}.
skip_combat(Role = #role{combat_pid = CombatPid, combat_type_list = CombatTypeList}) ->
    {CombatType, CombatPid} = lists:keyfind(CombatPid, 2, CombatTypeList),
    case combat_type_data:is_skip(CombatType) of 
        false -> 
            {false, ?T("当前战斗不能跳过战斗")};
        true when CombatType =:= ?COMBAT_TYPE_WORLD_BOSS ->
            case world_boss:can_skip_combat(Role) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    combat:skip_combat(CombatPid),
                    ok 
            end;
        true when CombatType =:= ?COMBAT_TYPE_ARENA ->
            case arena:can_skip_combat(Role) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    combat:skip_combat(CombatPid),
                    ok 
            end;
        true when CombatType =:= ?COMBAT_TYPE_ARENA_CLUSTER ->
            case arena_cluster:can_skip_combat(Role) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    combat:skip_combat(CombatPid),
                    ok
            end;
        true when CombatType =:= ?COMBAT_TYPE_EXPEDITION ->
            case expedition:can_skip_combat(Role) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    combat:skip_combat(CombatPid),
                    ok
            end;
        true when CombatType =:= ?COMBAT_TYPE_SECRET_DUN ->
            case secret_dun:can_skip_combat(Role) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    combat:skip_combat(CombatPid),
                    ok
            end;
        true when CombatType =:= ?COMBAT_TYPE_PLANES ->
            case planes:can_skip_combat(Role) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    combat:skip_combat(CombatPid),
                    ok
            end;
        true when CombatType =:= ?COMBAT_TYPE_VALENTINE_BOSS ->
            case holiday_valentine_boss:can_skip_combat(Role) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    combat:skip_combat(CombatPid),
                    ok
            end;
        true when CombatType =:= ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM ->
            case catch combat:skip_combat_sync(CombatPid) of
                {false, Msg} ->
                    {false, Msg};
                ok ->
                    ok;
                _ ->
                    {false, <<>>}
            end;
        true ->
            combat:skip_combat(CombatPid),
            ok
    end.

%% @doc 推送角色当前所有战斗类型
-spec push_combat_type(#role{}) -> ok.
push_combat_type(#role{combat_type_list = CombatTypeList}) ->
    CliL = [CombatType || {CombatType, _} <- CombatTypeList],
    sys_conn:pack_send(20063, {CliL}),
    ok.
