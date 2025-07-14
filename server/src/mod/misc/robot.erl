%%----------------------------------------------------
% 机器人数据
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(robot).
-export([
    find/4
    ,get/3
    ,gen_fight_objects/4
    ,gen_fight_objects2/4
    ,start_combat/2
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("item.hrl").

%% @doc 生成战斗信息
-spec gen_fight_objects(#role{}, RobotId::non_neg_integer(), #{}, role_id()) -> list().
gen_fight_objects(Role, RobotId, Args, RoleId) ->
    #{fight_objects := FightObjects} = gen_fight_objects2(Role, RobotId, Args, RoleId),
    FightObjects.

%% @doc 生成战斗信息 包括伙伴信息也返回
-spec gen_fight_objects2(#role{}, RobotId::non_neg_integer(), #{}, role_id()) -> #{}.
gen_fight_objects2(Role, RobotId, Args, RoleId) ->
    Info = #{partners := PL, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill}} = get(Role, RobotId, Args),
    #formation_data{pos = FightPosList} = formation_data:get_formation(FormationType),
    Fun = fun(P = #partner{id = PId}) ->
           FightPos = list_util:keyfind(PId, FightPosList),
           FO = partner_lib:gen_fight_object(RoleId, 0, P, combat_lib:is_leader(FightPos), RoleId, ?true),
           FO#fight_object{pos = FightPos}
    end,
    Info#{fight_objects => hallows_lib:gen_def_fight_object(HallowsId, HallowsStep, HallowsSkill) ++ [Fun(P) || P <- PL]}.

%% @doc 查找指定机器人的伙伴信息
find(Role = #role{max_power = MaxPower}, Bid, Id, Args) ->
    Data = #{partners := Partners} = robot_data:get(Bid),
    case list_util:nth(Partners, Id) of
        undefined ->
            false;
        P ->
            MaxNum = maps:get(max_num, Args, length(Partners)),
            NewArgs = maps:merge(#{power => MaxPower div MaxNum}, Args),
            [Partner | _] = create_partners([P], 1, Id, Data, Role, NewArgs, []),
            Partner
    end.

%% @doc 获取指定机器人数据
-spec get(#role{}, non_neg_integer(), #{}) -> #{}.
get(Role = #role{max_power = MaxPower}, Bid, Args) ->
    Data = #{partners := Partners, formation := Formation, lev := Lev, face := Face} = robot_data:get(Bid),
    Hallows = maps:get(hallows, Data, [{0, 0, 0}]),
    PLev = parse_(Lev, Role, Args),
    FormationType = util:rand_list(Formation),
    {HallowsId, HallowsStep, HallowsSkill} = util:rand_list(Hallows),
    MaxNum = maps:get(max_num, Args, length(Partners)),
    NewArgs = maps:merge(#{power => MaxPower div MaxNum}, Args),
    SpriteInfo = case robot_data:get_sprite_info(Bid) of
                     {Lev, BreakLev, Sprite1, Sprite2, Sprite3, Sprite4} ->
                         {Lev, BreakLev, [T || T = {_, SpriteId} <- [{1, Sprite1}, {2, Sprite2}, {3, Sprite3}, {4, Sprite4}], is_integer(SpriteId) andalso SpriteId > 0]};
                     _ ->
                         {0, 0, []}
                 end,
    #{partners => create_partners(Partners, 1, MaxNum, Data, Role, NewArgs, []), sprite_info => SpriteInfo, formation => FormationType, hallows =>{HallowsId, HallowsStep, HallowsSkill}, lev => PLev, face => Face}.
create_partners([], _Id, _MaxNum, _Data, _Role, _Args, L) ->
    L;
create_partners(_, _Id, 0, _Data, _Role, _Args, L) ->
    L;
create_partners([{Bid, Step, Star, PLevS}| T], Id, MaxNum, Data, Role, Args, L) when is_integer(Bid) andalso Bid > 0 ->
    create_partners([{Bid, Step, Star, PLevS, []}| T], Id, MaxNum, Data, Role, Args, L);
create_partners([{Bid, Step, Star, PLevS, OtherSetSkills}| T], Id, MaxNum, Data = #{id := _RobotId}, Role = #role{lev = RLev}, Args, L) when is_integer(Bid) andalso Bid > 0 ->
    AttrId = util:rand_list(maps:get(attr_id,Data,undefined)),
    {SetSkills, EqmIds} = robot_data:get_ext({Bid, Star}),
    %% 符文相关的逻辑之后要重新优化
%%    Artifacts = [{APos1 , I#item{extra = [{1, lists:nth(APos1, SetSkills)}]}} || {APos1, {ok, [I = #item{}]}} <- [{APos1, item:make(10421, ?true, 1)} || APos1 <- lists:seq(1, length(SetSkills))]],
    Eqm = [I#item{id = Type} || {ok, [I = #item{type = Type}]} <- [item:make(EqmId, ?true, 1) || EqmId <- EqmIds]],
    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
    MaxLev = partner_data:get_star_max_lev({Bid, Star}),
    PLev = if
               PLevS =:= avg -> util:check_range(RLev div MaxNum, 1, MaxLev);
               is_integer(PLevS) -> PLevS;
               true -> MaxLev
           end,
    P0 = partner:init_partner(Role, BaseData, Id, PLev, Star),
    P1 = P0#partner{id = Id, bid = Bid, lev = PLev, break_lev = Step, set_skills = SetSkills ++ OtherSetSkills, eqm = Eqm},
    P2 = P1#partner{skills = partner_lib:get_partner_skills1(P1)},
    P3 = #partner{all_attr = BaseAttr}= case match_attr(AttrId, P2, Role, Args) of
        {ok, Power, BaseAttr1} ->
            {NewStar, NewLev} =  recalc_show(Bid, Power),
            P2#partner{power = Power, all_attr = BaseAttr1, lev = NewLev, star = NewStar};
        BaseAttr1 = #attr{} -> partner_lib:calc_power(P2#partner{all_attr = BaseAttr1});
        _ -> partner_lib:calc_attr(Role, P2)
    end,
    RatioList = maps:get(ratio_list, Args, []),
    Ratio0 = maps:get(ratio, Args, 1000),
    P4 = #partner{all_attr = BaseAttr3} = case list_util:keyfind(Id, RatioList, Ratio0) of %% 属性比例处理
        1000 -> P3;
        Ratio ->
            BaseAttr2 = attr_calc:ratio(Ratio, BaseAttr),
            partner_lib:calc_power(P3#partner{all_attr = BaseAttr2})
    end,
    BaseRatio = maps:get(base_ratio, Args, 1000),
    P5 = case BaseRatio of
             1000 -> P4;
             _ ->
                 NewBaseAttr = attr_calc:base_ratio(BaseRatio, BaseAttr3),
                 partner_lib:calc_power(P4#partner{all_attr = NewBaseAttr})
         end,
    P = case maps:get(func, Args, undefined) of %% 特殊方法处理
        undefined -> P5;
        Func -> Func(P5, Data)
    end,
    create_partners(T, Id + 1, MaxNum - 1, Data, Role, Args, [P | L]);
create_partners([_Bid | T], Id, MaxNum, Data, Role, Args, L) ->
    create_partners(T, Id + 1, MaxNum, Data, Role, Args, L).

%% 等级转换处理
parse_(L, R, Args) when is_list(L) ->
    parse_(util:rand_list(L), R, Args);
parse_(Lev, _R, _Args) when is_integer(Lev) -> Lev;
parse_({lev, Min, Max}, #role{lev = RLev}, _Args) -> RLev + util:rand(Min, Max);
parse_({star_max_avg, Num}, #role{partner_bag = #partner_bag{partner_list = PList}}, _Args) -> 
    L1 = util:keys_sort([#partner.power], PList),
    L2 = lists:sublist(L1, Num),
    lists:sum([P#partner.star || P <- L2]) div length(L2);
parse_({star_max_avg, _Num}, _Role, Args) -> 
    maps:get(star_max_avg, Args, 5);
parse_({quality_max_avg, Num}, #role{partner_bag = #partner_bag{partner_list = PList}}, _Args) -> 
    L1 = util:keys_sort([#partner.power], PList),
    L2 = lists:sublist(L1, Num),
    lists:sum([P#partner.quality || P <- L2]) div length(L2);
parse_({quality_max_avg, _Num}, _Role, Args) -> 
    maps:get(quality_max_avg, Args, 1);
parse_({Min, Max}, _R, _Args) when is_integer(Min) andalso is_integer(Max) -> util:rand(Min, Max);
parse_(_Conf, _R, _Args) ->
    ?ERR("Conf==~w", [_Conf]),
    throw({error, _Conf}).

%% @doc 属性匹配
match_attr(L, PData, R, Args) when is_list(L) ->
    match_attr(util:rand_list(L), PData, R, Args);
match_attr({power_max_avg, Num}, _PData, #role{partner_bag = #partner_bag{partner_list = PList}}, _Args) ->
%%    ?DEBUG("robot_data_attr_power_max_avg===~w", [Num]),
    L1 = util:keys_sort([#partner.power], PList),
    L2 = lists:sublist(L1, Num),
    attr_type:avg_attr([P#partner.all_attr || P <- L2]);
match_attr({power_to_attr, Id}, #partner{bid = _Bid, type = Type, star = Star}, _Role, Args) ->
    Power = maps:get(power, Args),
    {RangeMin, RangeMax} = robot_data:get_const(distribution_fluctuation),
    Range = util:round(Power * util:rand(RangeMin, RangeMax) / 1000),
    NewPower = Power + Range,  %% 战力波动
    Attr = #attr{hp_max = HpMax, atk = Atk, def = Def, speed = Speed} = robot_data:get_attr({Id, Type, Star}),
    NewAttr = Attr#attr{hp_max = round(NewPower * HpMax / 1000), atk = round(NewPower * Atk / 1000), def = round(NewPower * Def / 1000), speed = round(NewPower * Speed / 1000)},
    %% ?DEBUG("power_to_attr power:~w bid:~w id:~w Attr:~w", [Power, _Bid, Id, NewAttr]),
    ShowPower = attr_data:partner_base_power(NewAttr) div 1000,
    {ok, ShowPower, NewAttr};
match_attr(AttrId, #partner{type = Type, lev = Lev}, #role{}, _Args) ->
%%    ?DEBUG("robot_data_attr===~w", [AttrId]),
    robot_data:get_attr_by_lev({AttrId, Type, Lev}).

%% 修正显示等级星级
recalc_show(Bid, PowerAvg) ->
    Lev = case robot_data:lev(PowerAvg) of
              LevT when is_integer(LevT) -> LevT;
              _ -> 10
          end,
    PMaxLev = lists:max(robot_data:max_lev(Bid)),
    NewLev = min(Lev, PMaxLev),
    Star = case robot_data:star({Bid, NewLev}) of
               StarT when is_integer(StarT) -> StarT;
               _ -> 5
           end,
    {Star, NewLev}.

start_combat(Role, RobotId) ->
    {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
    AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
    AtkGroup =  sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AtkGroup0,
    DefGroup = robot:gen_fight_objects(Role, RobotId, #{}, {1, <<>>}),
    #{formation := FL} = robot_data:get(RobotId),
    BFormationType = util:rand_list(FL),
    {ok, CombatRole} = role_convert:do(combat_role, Role),
    Combat = #combat{
        attack_list = AtkGroup
        , defend_list = DefGroup
        , type = ?COMBAT_TYPE_TEST
        , ext_args = []
        , combat_roles = [CombatRole]
        , combat_map = 20001
        , formation = [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, 1}]
    },
    combat:start(Combat).
