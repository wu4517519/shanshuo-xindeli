%%----------------------------------------------------
%% 精灵古树
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(sprite_tree).
-export([
    init/0
    ,login/1
    ,login_out/1
    ,info/1
    ,calc_attr/1
    ,lev_up/1
    ,break/1
    ,set_sprite/2
    ,set_sprite/3
    ,get_skills/1
    ,get_skills_by_type/2
    ,gen_fight_object/1
    ,gen_fight_object/4

    ,gen_robot_fight_object/1
    ,gen_robot_fight_object/3

    ,get_sprite_lev/1
    ,get_sprite_lev/2
    ,get_sprite_lev/3
    ,calc_power/1
    ,calc_sprite_power/1
    ,gen_fight_object_type/2
    ,gen_fight_object_type/3
    ,calc_attr_by_lev/2
]).
-include("common.hrl").
-include("role.hrl").
-include("sprite.hrl").
-include("combat.hrl").
-include("skill.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("vip.hrl").
-include("formation.hrl").

%% @doc 初始化
init() ->
    PlanList = sprite_formation:init_plan_list(),
    FormationList = sprite_formation:init_formation_list([]),
    #m_sprite_tree{plan_list = PlanList, formation_list = FormationList}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_vip = #m_vip{lev = VipLev}}) ->
    Role1 = calc_sprites(Role),
    NRole = #role{m_sprite_tree = #m_sprite_tree{power = Power}} = calc_attr(Role1),
    put(sprite_tree_power, Power),
    NewRole =
    case var:get_var(NRole, other, ?var_other_sprite_tree_power_log, ?false) of
        ?false ->
            case Power > 0 of
                true ->
                    SpritePower = calc_sprite_power(NRole),
                    Msg = util:fbin("vip=~w,属性战力=~w,精灵战力=~w,", [VipLev, max(0, Power - SpritePower), SpritePower]),
                    log:save(custom, {Role, <<"古树战力"/utf8>>, [{msg, Msg}]});
                _ ->
                    skip
            end,
            var:set_var(NRole, other, ?var_other_sprite_tree_power_log, ?true);
        _ ->
            NRole
    end,
    {ok, NewRole}.

%% @doc 登录
-spec login_out(#role{}) -> ok.
login_out(Role = #role{m_vip = #m_vip{lev = VipLev}, m_sprite_tree = #m_sprite_tree{power = Power}}) ->
    case get(sprite_tree_power) of
        OldPower when is_integer(OldPower) andalso OldPower =/= Power ->
            SpritePower = calc_sprite_power(Role),
            Msg = util:fbin("vip=~w,属性战力=~w,精灵战力=~w,", [VipLev, max(0, Power - SpritePower), SpritePower]),
            log:save(custom, {Role, <<"古树战力"/utf8>>, [{msg, Msg}]});
        _ ->
            skip
    end,
    ok.

%% @doc 登录
-spec info(#role{}) -> {ok, #role{}}.
info(Role = #role{m_sprite_tree = #m_sprite_tree{lev = Lev, break_lev = BreakLev, all_attr = Attr, sprites = Sprites, power = Power}}) ->
%%    Power = calc_power(Role),
    sys_conn:pack_send(26510, {Lev, BreakLev, Attr, Sprites, Power}).

calc_power(Role = #role{m_sprite_tree = #m_sprite_tree{all_attr = Attr}}) ->
    Power = attr_data:partner_base_power(Attr) div 1000,
    SpritePower = calc_sprite_power(Role),
    Power + SpritePower.
calc_sprite_power(#role{m_sprite_tree = #m_sprite_tree{sprites = Sprites}}) ->
    lists:sum([sprite_data:get_sprite_power(BidT) || {_, BidT} <- Sprites]).

%% @doc 古树升级
-spec lev_up(#role{}) -> {ok, #role{}}.
lev_up(Role = #role{m_sprite_tree = #m_sprite_tree{lev = Lev, break_lev = BreakLev}}) ->
    MaxLev = get_max_lev(Role),
    case Lev >= MaxLev of
        false ->
            case sprite_data:get_tree_lev_expend(Lev) of
                Expend = [_|_] ->
                    Loss = format:val_to_loss(Expend, sprite_tree_lev_up),
                    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                        {ok, NRole = #role{m_sprite_tree = MS}, _} ->
                            log:log_gain(Loss, Role, NRole, ?log_sprite_tree_lev_up, util:fbin("古树进阶,lev=~w break_lev=~w", [Lev, BreakLev])),
                            NewMS = MS#m_sprite_tree{lev = Lev + 1},
                            NewRole1 = NRole#role{m_sprite_tree = NewMS},
                            NewRole = calc_attr(NewRole1),
                            info(NewRole),
                            arena_elite_mirror:update_mirror(NewRole),
                            NewRole2 = role_trigger:fire([#evt_sprite_tree{}], NewRole),
                            NewRole3 = sprite_hatch:fire(NewRole2),
                            {ok, NewRole3};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("古树已满级")}
            end;
        _ ->
            {false, ?T("已满级")}
    end.

%% @doc 古树等级上限
-spec get_max_lev(#role{}) -> {ok, #role{}}.
get_max_lev(#role{m_sprite_tree = #m_sprite_tree{break_lev = BreakLev}}) ->
    sprite_data:get_tree_max_lev(BreakLev).

%% @doc 古树等级与精灵 新接口
-spec get_sprite_lev(#role{} | #role_robot{}, pos_integer()) -> {pos_integer(), list()}.
get_sprite_lev(Role, Type) ->
    get_sprite_lev(Role, Type, 1).

%% @doc 古树等级与精灵 新接口
-spec get_sprite_lev(#role{} | #role_robot{}, pos_integer(), pos_integer()) -> {pos_integer(), list()}.
get_sprite_lev(Role = #role{lev = RoleLev, m_sprite_tree = #m_sprite_tree{lev = Lev}}, Type, Team) ->
    case RoleLev >= ?sprite_open_lev of
        true ->
            Sprites = sprite_formation:get_type_info(Role, Type, Team),
            {Lev, Sprites};
        _ ->
            {0, []}
    end;
get_sprite_lev(Role = #role_robot{lev = RoleLev, m_sprite_tree = #m_sprite_tree{lev = Lev}}, Type, Team) ->
    case RoleLev >= ?sprite_open_lev of
        true ->
            Sprites = sprite_formation:get_type_info(Role, Type, Team),
            {Lev, Sprites};
        _ ->
            {0, []}
    end.

%% @doc 古树等级与精灵
-spec get_sprite_lev(#role{} | #role_robot{}) -> {pos_integer(), list()}.
get_sprite_lev(#role{lev = RoleLev, m_sprite_tree = #m_sprite_tree{lev = Lev, sprites = Sprites}}) ->
    case RoleLev >= ?sprite_open_lev of
        true ->
            {Lev, Sprites};
        _ ->
            {0, []}
    end;
get_sprite_lev(#role_robot{lev = RoleLev, m_sprite_tree = #m_sprite_tree{lev = Lev, sprites = Sprites}}) ->
    case RoleLev >= ?sprite_open_lev of
        true ->
            {Lev, Sprites};
        _ ->
            {0, []}
    end.

%% @doc 古树进阶
-spec break(#role{}) -> {ok, #role{}}.
break(Role = #role{m_sprite_tree = #m_sprite_tree{lev = Lev, break_lev = BreakLev}}) ->
    MaxLev = get_max_lev(Role),
    case Lev >= MaxLev of
        true ->
            case sprite_data:get_tree_break_expend(BreakLev) of
                Expend = [_|_] ->
                    Loss = format:val_to_loss(lists:reverse(Expend), sprite_tree_break),
                    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                        {ok, NRole = #role{m_sprite_tree = MS}, _} ->
                            log:log_gain(Loss, Role, NRole, ?log_sprite_tree_break, util:fbin("古树进阶,lev=~w break_lev=~w", [Lev, BreakLev])),
                            NewMS = MS#m_sprite_tree{break_lev = BreakLev + 1},
                            NewRole1 = NRole#role{m_sprite_tree = NewMS},
                            NewRole2 = calc_sprites(NewRole1),
                            NewRole = calc_attr(NewRole2),
                            arena_elite_mirror:update_mirror(NewRole),
                            info(NewRole),
                            NewRole3 = sprite_hatch:fire(NewRole),
                            {ok, NewRole3};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("古树已满阶")}
            end;
        _ ->
            {false, ?T("等级未满, 不能进阶")}
    end.

%% @doc 古树布置精灵
-spec set_sprite(#role{}, PosInfo :: list()) -> {ok, #role{}}.
set_sprite(Role = #role{m_sprite_tree  = #m_sprite_tree{lev = Lev, break_lev = BreakLev, sprites = Sprites}}, NewSprites) ->
    case check_arg(Sprites, NewSprites) of
        false ->
            {false, ?T("参数错误")};
        _ ->
            {GainIds, LossIds} = calc_gain_loss(NewSprites, Sprites, [], []),
            Gain = format:val_to_gain([{AddId, 1} || AddId <- GainIds], sprite_tree_set_sprite),
            Loss = format:val_to_loss([{LossId, 1} || LossId <- LossIds], sprite_tree_set_sprite),
            ?DEBUG("GainIds=~w, LossIds=~w", [GainIds, LossIds]),
            case role_gain:do(Role, Gain ++ Loss) of
                {ok, NRole = #role{m_sprite_tree = MS}} ->
                    log:log_gain(Gain, Role, NRole, ?LS("一键设置精灵"), util:fbin("lev=~w,break_lev=~w,设置前=~w,设置后=~w,Gain=~w,loss=~w",
                        [Lev, BreakLev,Sprites,NewSprites, GainIds, LossIds])),
                    NewMS = MS#m_sprite_tree{sprites = NewSprites},
                    NewRole1 = NRole#role{m_sprite_tree = NewMS},
                    NewRole = calc_attr(NewRole1),
                    info(NewRole),
                    arena_elite_mirror:update_mirror(NewRole),
                    NewRole3 = sprite_hatch:fire(NewRole),
                    NewRole4 = sprite_formation:sprite_tree_set_sprites(NewRole3, NewSprites),
                    {ok, NewRole4};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end
    end.
calc_gain_loss([], _Sprites, GainIds, LossIds) ->
    SortGainIds = lists:usort(GainIds),
    SortLossIds = lists:usort(LossIds),
    {SortGainIds -- SortLossIds, SortLossIds -- SortGainIds};
calc_gain_loss([{Pos, 0} | PosInfo], Sprites, GainIds, LossIds) ->
    case list_util:keyfind(Pos, Sprites, 0) of
        0 -> calc_gain_loss(PosInfo, Sprites, GainIds, LossIds);
        Id -> calc_gain_loss(PosInfo, lists:keyreplace(Pos, 1, Sprites, {Pos, 0}), [Id | GainIds], LossIds)
    end;
calc_gain_loss([{Pos, Id} | PosInfo], Sprites, GainIds, LossIds) ->
    {NewGainIds, NewSprites1} = case list_util:keyfind(Pos, Sprites, 0) of
        0 -> {GainIds, Sprites};
        Id -> {GainIds, Sprites};
        OldId -> {[OldId | GainIds], lists:keyreplace(Pos, 1, Sprites, {Pos, 0})}
    end,
    {NewLossIds, NewSprites} = case lists:keyfind(Id, 2, NewSprites1) of
        {Pos2, _} -> {LossIds, lists:keyreplace(Pos2, 1, NewSprites1, {Pos2, 0})};
        _ -> {[Id | LossIds], NewSprites1}
    end,
    calc_gain_loss(PosInfo, NewSprites, NewGainIds, NewLossIds).
check_arg(Sprites, PosInfo) ->
    check_pos(Sprites, PosInfo) andalso check_id(PosInfo).
check_pos(Sprites, PosInfo) ->
    PosLists = lists:usort([Pos2 || {Pos2, _Id2} <- PosInfo]),
    length(PosLists) == length(PosInfo) andalso lists:usort([Pos1 || {Pos1, _Id1} <- Sprites]) == PosLists.
check_id([]) -> true;
check_id([{_Pos, 0} | PosInfo]) -> check_id(PosInfo);
check_id([{_Pos, Id} | PosInfo]) ->
    case lists:keyfind(Id, 2, PosInfo) of
        false ->
            SpriteType = sprite_data:get_sprite_type(Id),
            SpriteTypeLists = [sprite_data:get_sprite_type(IdT) || {_, IdT} <- PosInfo],
            case lists:member(SpriteType, SpriteTypeLists) of
                true -> false;
                _ when is_integer(SpriteType) -> check_id(PosInfo);
                _ -> false
            end;
        _ -> false
    end.


%% @doc 古树布置精灵
-spec set_sprite(#role{}, Pos :: integer(), Id :: integer()) -> {ok, #role{}}.
set_sprite(Role = #role{m_sprite_tree = #m_sprite_tree{lev = Lev, break_lev = BreakLev, sprites = Sprites}}, Pos, 0) ->
    case lists:keyfind(Pos, 1, Sprites) of
        {_, AddId} ->
            Gain = case AddId > 0 of
                       true -> format:val_to_gain([{AddId, 1}], sprite_tree_set_sprite);
                       _ -> []
                   end,
            case role_gain:do(Role, Gain) of
                {ok, NRole = #role{m_sprite_tree = MS}} ->
                    log:log_gain(Gain, Role, NRole, ?log_sprite_tree_break, util:fbin("古树布置精灵,lev=~w break_lev=~w", [Lev, BreakLev])),
                    NewSprites =  lists:keystore(Pos, 1, Sprites, {Pos, 0}),
                    NewMS = MS#m_sprite_tree{sprites = NewSprites},
                    NewRole1 = NRole#role{m_sprite_tree = NewMS},
                    NewRole = calc_attr(NewRole1),
                    info(NewRole),
                    arena_elite_mirror:update_mirror(NewRole),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("该位置未解锁")}
    end;
set_sprite(Role = #role{m_sprite_tree = #m_sprite_tree{lev = Lev, break_lev = BreakLev, sprites = Sprites}}, Pos, Id) ->
    case lists:keytake(Pos, 1, Sprites) of
        {value, {_, AddId}, OtherLists} ->
            SpriteType = sprite_data:get_sprite_type(Id),
            SpriteTypeLists = [sprite_data:get_sprite_type(IdT) || {_, IdT} <- OtherLists],
            case lists:member(SpriteType, SpriteTypeLists) of
                true -> {false, ?T("已设置同类的精灵")};
                _ when is_integer(SpriteType) ->
                    Gain = case AddId > 0 of
                               true -> format:val_to_gain([{AddId, 1}], sprite_tree_set_sprite);
                               _ -> []
                           end,
                    Loss = case Id == 0 of
                               true -> [];
                               _ -> format:val_to_loss([{Id, 1}], sprite_tree_set_sprite)
                           end,
                    case role_gain:do(Role, Loss ++ Gain) of
                        {ok, NRole = #role{m_sprite_tree = MS}} ->
                            log:log_gain(Loss ++ Gain, Role, NRole, ?log_sprite_tree_break, util:fbin("古树布置精灵,lev=~w break_lev=~w", [Lev, BreakLev])),
                            NewSprites =  lists:keystore(Pos, 1, Sprites, {Pos, Id}),
                            NewMS = MS#m_sprite_tree{sprites = NewSprites},
                            NewRole1 = NRole#role{m_sprite_tree = NewMS},
                            NewRole = calc_attr(NewRole1),
                            info(NewRole),
                            arena_elite_mirror:update_mirror(NewRole),
                            NewRole2 = role_trigger:fire([#evt_sprite_set_pos{}], NewRole),
                            NewRole3 = sprite_hatch:fire(NewRole2),
                            NewRole4 = sprite_formation:sprite_tree_set_sprites(NewRole3, Pos, Id),
                            {ok, NewRole4};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("该位置未解锁")}
    end.

%% @doc 计算古树精灵位置
-spec calc_sprites(#role{}) -> #role{}.
calc_sprites(Role = #role{m_sprite_tree = MS = #m_sprite_tree{sprites = Sprites, break_lev = BreakLev}}) ->
    MaxPos = sprite_data:get_limit_sprite_num(BreakLev),
    Fun = fun(Pos, Acc) ->
        case lists:keymember(Pos, 1, Acc) of
            true -> Acc;
            _ -> [{Pos, 0} | Acc]
        end
          end,
    NSprites = lists:foldl(Fun, Sprites, lists:seq(1, MaxPos)),
    NewRole = Role#role{m_sprite_tree = MS#m_sprite_tree{sprites = NSprites}},
    case length(Sprites) =:= length(NSprites) of
        true ->
            NewRole;
        _ ->
            NewRole1 = sprite_formation:add_pos(NewRole),
            NewRole1
    end.

%% @doc 计算古树属性
-spec calc_attr_by_lev(pos_integer(), pos_integer()) -> #attr{}.
calc_attr_by_lev(Lev, BreakLev) ->
    InitAttr = sprite_data:get_tree_attr(),
    %% 操作1: 基本属性
    BaseAttr = lev_attr_addition(InitAttr, Lev, BreakLev),
    BreakAttr = sprite_data:get_break_attr(BreakLev),
    {ok, #attr_calc{attr = AttrAdd2, attr_no_ratio = AttrNoRatio, ratio = Ratio2}} = attr_data:do_sub_list(BreakAttr, ?attr_calc_val_no_ratio, ?attr_calc_val_no_ratio, #attr_calc{}),
    AllAttr3 = attr_data:mix_attr_and_attr(BaseAttr, AttrAdd2),
    AllAttr4 = attr_data:mix_attr_and_ratio(AllAttr3, Ratio2),
    AllAttr5 = attr_data:mix_attr_and_attr(AllAttr3, AllAttr4),
    attr_data:mix_attr_and_attr(AttrNoRatio, AllAttr5).

%% @doc 计算古树属性
-spec calc_attr(#role{}) -> #role{}.
calc_attr(Role = #role{m_sprite_tree = MS = #m_sprite_tree{lev = Lev, break_lev = BreakLev}}) ->
    InitAttr = sprite_data:get_tree_attr(),
    %% 操作1: 基本属性
    BaseAttr = lev_attr_addition(InitAttr, Lev, BreakLev),
    Skills = get_skills(Role),
    SkillAttr = skill_lib:skill_attrs(Lev, partner_lib:do_remove_skills(Skills)),
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(SkillAttr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    BaseAttrT1 = attr_data:mix_attr_and_attr(BaseAttr, AttrAdd),
    BaseAttrT2 = attr_data:mix_attr_and_ratio(BaseAttrT1, Ratio),
    BaseAttr2 = attr_data:mix_attr_and_attr(BaseAttrT1, BaseAttrT2),

    BreakAttr = sprite_data:get_break_attr(BreakLev),
    {ok, #attr_calc{attr = AttrAdd2, attr_no_ratio = AttrNoRatio, ratio = Ratio2}} = attr_data:do_sub_list(BreakAttr, ?attr_calc_val_no_ratio, ?attr_calc_val_no_ratio, #attr_calc{}),
    AllAttr3 = attr_data:mix_attr_and_attr(BaseAttr2, AttrAdd2),
    AllAttr4 = attr_data:mix_attr_and_ratio(AllAttr3, Ratio2),
    AllAttr5 = attr_data:mix_attr_and_attr(AllAttr3, AllAttr4),
    AllAttr = attr_data:mix_attr_and_attr(AttrNoRatio, AllAttr5),
    Role1 = #role{m_sprite_tree = MS2 = #m_sprite_tree{max_power = MaxPower}} = Role#role{m_sprite_tree = MS#m_sprite_tree{all_attr = AllAttr}},
    NewPower = calc_power(Role1),
    NewMS2 = MS2#m_sprite_tree{max_power = max(MaxPower, NewPower), power = NewPower},
    Role1#role{m_sprite_tree = NewMS2}.
lev_attr_addition(Attr = #attr{atk = Atk, def = Def, hp_max = HpMax, speed = Speed}, Lev, BreakLev) ->
    {BaseGroupHp, BaseGroupAtk, BaseGroupDef, BaseGroupSpeed} = sprite_data:get_lev_group(),
    {AddeGroupHp, AddeGroupAtk, AddeGroupDef, SpeedeGroupDef} = sprite_data:get_break_group(BreakLev),
    GroupAtk = BaseGroupAtk * AddeGroupAtk * 0.001 * 0.001,
    GroupHp = AddeGroupHp * BaseGroupHp * 0.001 * 0.001,
    GroupDef = BaseGroupDef * AddeGroupDef * 0.001 * 0.001,
    GroupSpeed = BaseGroupSpeed * SpeedeGroupDef * 0.001 * 0.001,
    Attr#attr{atk = Atk + Lev * GroupAtk, hp_max = HpMax + Lev * GroupHp, def = Def + Lev * GroupDef, speed = Speed + Lev * GroupSpeed}.

%% @doc 获取古树技能
-spec get_skills(#role{}) -> list().
get_skills(#role{m_sprite_tree = #m_sprite_tree{sprites = Sprites}}) ->
    lists:flatten([sprite_data:get_sprite_skill(SpritesId) || {_, SpritesId} <- Sprites]).

%% @doc 获取古树技能
-spec get_skills_by_type(#role{}, Type::pos_integer()) -> list().
get_skills_by_type(Role, Type) ->
    Sprites = sprite_formation:get_type_info(Role, Type, 1),
    lists:flatten([sprite_data:get_sprite_skill(SpritesId) || {_, SpritesId} <- Sprites]).

%% @doc 转换精灵阵法对应阵容
-spec gen_fight_object_type(#role{}, pos_integer()) -> list().
gen_fight_object_type(Role, Type) ->
    gen_fight_object_type(Role, Type, 1).

%% @doc 转换精灵阵法对应阵容
-spec gen_fight_object_type(#role{}, pos_integer(), pos_integer()) -> list().
gen_fight_object_type(Role = #role{lev = RoleLev, m_sprite_tree = #m_sprite_tree{lev = Lev, all_attr = Attr}}, Type, Team) ->
    case RoleLev >= ?sprite_open_lev of
        true ->
            Sprites = sprite_formation:get_type_info(Role, Type, Team),
            gen_fight_object(RoleLev, Lev, Attr, Sprites);
        _ ->
            []
    end;
gen_fight_object_type(Robot = #role_robot{lev = RoleLev, m_sprite_tree = #m_sprite_tree{lev = Lev, all_attr = Attr}}, Type, Team) ->
    case RoleLev >= ?sprite_open_lev of
        true ->
            Sprites = sprite_formation:get_type_info(Robot, Type, Team),
            gen_fight_object(RoleLev, Lev, Attr, Sprites);
        _ -> []
    end;
gen_fight_object_type(_, _, _) -> [].


%% @doc 转换古树战斗单位
-spec gen_fight_object(#role{}) -> list().
gen_fight_object(Role) ->
    gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_CHAPTER).
%% gen_fight_object(#role{lev = RoleLev, m_sprite_tree = #m_sprite_tree{lev = Lev, all_attr = Attr, sprites = Sprites}}) ->
%%     case RoleLev >= ?sprite_open_lev of
%%         true ->
%%             gen_fight_object(RoleLev, Lev, Attr, Sprites);
%%         _ -> []
%%     end;
%% gen_fight_object(#role_robot{lev = RoleLev, m_sprite_tree = #m_sprite_tree{lev = Lev, all_attr = Attr, sprites = Sprites}}) ->
%%     case RoleLev >= ?sprite_open_lev of
%%         true ->
%%             gen_fight_object(RoleLev, Lev, Attr, Sprites);
%%         _ -> []
%%     end;
%% gen_fight_object(_) -> [].
gen_fight_object(RoleLev, Lev, Attr, Sprites) ->
    case RoleLev >= ?sprite_open_lev of
        true when is_record(Attr, attr) ->
            Skills = lists:flatten([sprite_data:get_sprite_skill(SpritesId) || {_, SpritesId} <- lists:keysort(1, Sprites)]),
            {ActiveSkillIds, PassiveSkillIds} = skill_lib:split_skills(Skills),
            ActiveSkills = [skill_data:get_skill(SId) || SId <- ActiveSkillIds],
            PassiveSkills = [skill_data:get_skill(SId) || SId <- PassiveSkillIds],
            ?DEBUG("精灵战斗信息 ActiveSkillIds=~w PassiveSkillIds=~w", [ActiveSkillIds, PassiveSkillIds]),
            [#fight_object{base_attr = Attr
                ,fight_attr = Attr
                ,hp = Attr#attr.hp_max
                ,hp_max = Attr#attr.hp_max
                ,object_id = 1
                ,object_bid = 1
                ,object_name = ?T("精灵")
                ,lev = Lev
                ,object_type = ?FIGHT_TYPE_SPRITE
                ,active_skills = ActiveSkills
                ,passive_skills = PassiveSkills
                ,skill_order = ActiveSkillIds
                ,initial_hp_max = Attr#attr.hp_max
                ,sprites = Sprites
            }];
        _ ->
            []
    end.
%% @doc 机器人精灵转换成战斗单位
gen_robot_fight_object(RobotId) ->
    case robot_data:get_sprite_info(RobotId) of
        {Lev, BreakLev, Sprite1, Sprite2, Sprite3, Sprite4} when Lev > 0 ->
            Fun = fun(SpriteIdT, {Order, Acc}) ->
                case is_integer(SpriteIdT) of
                    true ->
                        {Order + 1, Acc ++ [{Order, SpriteIdT}]};
                    _ ->
                        {Order, Acc}
                end
            end,
            Sprites = lists:foldl(Fun, {1, []}, [Sprite1, Sprite2, Sprite3, Sprite4]),
            gen_robot_fight_object(Lev, BreakLev, Sprites);
        _ ->
            []
    end.
gen_robot_fight_object(Lev, _BreakLev, []) when Lev > 0 -> [];
gen_robot_fight_object(Lev, BreakLev, Sprites) when Lev > 0 ->
    InitAttr = sprite_data:get_tree_attr(),
    %% 操作1: 基本属性
    BaseAttr = lev_attr_addition(InitAttr, Lev, BreakLev),
    Skills = lists:flatten([sprite_data:get_sprite_skill(SpritesId) || {_, SpritesId} <- lists:keysort(1, Sprites)]),
    SkillAttr = skill_lib:skill_attrs(Lev, partner_lib:do_remove_skills(Skills)),
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(SkillAttr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    BaseAttrT1 = attr_data:mix_attr_and_attr(BaseAttr, AttrAdd),
    BaseAttrT2 = attr_data:mix_attr_and_ratio(BaseAttrT1, Ratio),
    BaseAttr2 = attr_data:mix_attr_and_attr(BaseAttrT1, BaseAttrT2),

    BreakAttr = sprite_data:get_break_attr(BreakLev),
    {ok, #attr_calc{attr = AttrAdd2, attr_no_ratio = AttrNoRatio, ratio = Ratio2}} = attr_data:do_sub_list(BreakAttr, ?attr_calc_val_no_ratio, ?attr_calc_val_no_ratio, #attr_calc{}),
    AllAttr3 = attr_data:mix_attr_and_attr(BaseAttr2, AttrAdd2),
    AllAttr4 = attr_data:mix_attr_and_ratio(AllAttr3, Ratio2),
    AllAttr5 = attr_data:mix_attr_and_attr(AllAttr3, AllAttr4),
    Attr = attr_data:mix_attr_and_attr(AttrNoRatio, AllAttr5),

    {ActiveSkillIds, PassiveSkillIds} = skill_lib:split_skills(Skills),
    ActiveSkills = [skill_data:get_skill(SId) || SId <- ActiveSkillIds],
    PassiveSkills = [skill_data:get_skill(SId) || SId <- PassiveSkillIds],
    [#fight_object{base_attr = Attr
        ,fight_attr = Attr
        ,hp = Attr#attr.hp_max
        ,hp_max = Attr#attr.hp_max
        ,object_id = 1
        ,object_bid = 1
        ,object_name = ?T("精灵")
        ,lev = Lev
        ,object_type = ?FIGHT_TYPE_SPRITE
        ,active_skills = ActiveSkills
        ,passive_skills = PassiveSkills
        ,skill_order = ActiveSkillIds
        ,initial_hp_max = Attr#attr.hp_max
        ,sprites = Sprites
    }];
gen_robot_fight_object(_, _, _) -> [].
