%%----------------------------------------------------
%% 精英赛镜像阵容处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_mirror).
-export([
    update_mirror/1
    ,get_mirror/1
    ,do_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").
-include("partner.hrl").
-include("formation.hrl").
-include("looks.hrl").
-include("guild.hrl").
-include("combat.hrl").
-include("sprite.hrl").
-include("guild_skill.hrl").

%% @doc 镜像数据版本转换
do_ver({arena_elite_role, Ver = 1, Id, Name,Lev,Sex,Gid,Gname,Face,Power,LookId,Score,EliteLev,Time,AvatarId,IsKing,Defense}) ->
%%    Manifesto = arena_elite_data:init_manifesto(),
    Manifesto = [],
    do_ver({arena_elite_role, Ver + 1, Id, Name, Lev, Sex, Gid, Gname, Face, Power, LookId, Score, EliteLev, Time, AvatarId, IsKing, Defense, Manifesto});
do_ver({arena_elite_role, Ver = 2, Id, Name,Lev,Sex,Gid,Gname,Face,Power,LookId,Score,EliteLev,Time,AvatarId,IsKing,Defense, Manifesto}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_ver({arena_elite_role, Ver + 1, Id, Name, Lev, Sex, Gid, Gname, Face, Power, LookId, Score, EliteLev, Time, AvatarId, IsKing, Defense, Manifesto, FaceUpdateTime, FaceFile});
do_ver({arena_elite_role, Ver = 3, Id, Name,Lev,Sex,Gid,Gname,Face,Power,LookId,Score,EliteLev,Time,AvatarId,IsKing,Defense, Manifesto, FaceUpdateTime, FaceFile}) ->
    BreakGroups = [],
    do_ver({arena_elite_role, Ver + 1, Id, Name, Lev, Sex, Gid, Gname, Face, Power, LookId, Score, EliteLev, Time, AvatarId, IsKing, Defense, Manifesto, FaceUpdateTime, FaceFile, BreakGroups});
do_ver(Data = #arena_elite_role{ver = ?arena_arena_elite_role_ver, defense = Defense}) ->
    NewDefense = [{Type, [do_defense_ver(DefenseT2) || DefenseT2 <- DefenseT]} || {Type, DefenseT} <- Defense],
    Data#arena_elite_role{defense = NewDefense}.
do_defense_ver({arena_elite_rival_defense, Order, FormationType, HallowsId, HallowsLev, HallowsSkillLev, PartnerInfos}) ->
    HallowsLookId = 0,
    HallowsLucky = 0,
    HallowsSeal = 0,
    HallowsAllLookIds = [],
    Extra = [],
    do_defense_ver({arena_elite_rival_defense, Order, FormationType, HallowsId, HallowsLev, HallowsSkillLev, PartnerInfos,
        HallowsLookId, HallowsLucky, HallowsSeal, HallowsAllLookIds, Extra
    });
do_defense_ver(Data = #arena_elite_rival_defense{}) ->
    Data;
do_defense_ver(Data) ->
    ?ERR("错误的精英赛布阵镜像数据:~w", [Data]),
    Data.


%% @doc 刷新镜像数据处理
-spec get_mirror(role_id()) -> #arena_elite_role{} | false.
get_mirror(Id) ->
    case ets:lookup(arena_elite_mirror, Id) of
        [R = #arena_elite_role{}|_] -> R;
        _ -> false
    end.

%% @doc 刷新镜像数据处理
-spec update_mirror(#role{}) -> ok.
update_mirror(Role = #role{id = Id}) ->
    {OldNormalDefens, OldNormalPower, OldKingDefens, OldKingPower} = get_mirror_defense(Id),
    {NormalDefens, NormalPower, KingDefens, KingPower} = to_arena_elite_defens(Role),
    LimitMirrorPowerRio = arena_elite_data:get_constant(update_mirror_battlenum_condition),
    LimitPower = util:ceil(OldNormalPower * LimitMirrorPowerRio * 0.001),
    NewNormalDefens = util:if_true(NormalPower >= LimitPower, NormalDefens, OldNormalDefens),
    LimitPower2 = util:ceil(OldKingPower * LimitMirrorPowerRio * 0.001),
    NewKingDefens = util:if_true(KingPower >= LimitPower2, KingDefens, OldKingDefens),
    case NewNormalDefens == OldNormalDefens andalso NewKingDefens == OldKingDefens of
        true -> ok;
        _ ->
            CRole = to_arena_role(Role, NewNormalDefens, NewKingDefens),
            ets:insert(arena_elite_mirror, CRole),
            dets:insert(arena_elite_mirror, CRole)
    end.
get_mirror_defense(Id) ->
    Defense =  util:ets_lookup_element(arena_elite_mirror, Id, #arena_elite_role.defense, []),
    {NormalDefens, NormalPower} = get_power(?m_arena_elite_defens_normal, Defense),
    {KingDefens, KingPower} = get_power(?m_arena_elite_defens_king, Defense),
    {NormalDefens, NormalPower, KingDefens, KingPower}.
get_power(Type, Defense) ->
    case lists:keyfind(Type, 1, Defense) of
        {_, L} ->
            Power = lists:sum([lists:sum([PowerT || #arena_partners_info{power = PowerT} <- PosInfos]) || #arena_elite_rival_defense{partner_infos = PosInfos} <- L]),
            {L, Power};
        _ -> {[], 0}
    end.
to_arena_elite_defens(R = #role{m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr, break_lev = SpriteBreak}, partner_bag = #partner_bag{partner_list = PList}}) ->
%%    {_, _, NormalDefens} = arena_elite_lib:get_formation_sys(R, ?m_arena_elite_defens_normal),
%%    {_, _, KingDefens} = arena_elite_lib:get_formation_sys(R, ?m_arena_elite_defens_king),
    NormalDefens = get_defens(R, ?m_arena_elite_defens_normal),
    KingDefens = get_defens(R, ?m_arena_elite_defens_king),
    Fun = fun({Order, FormationType, PosInfo, HallowsId}, {Acc, Acc2, SpriteFormationType}) ->
        case [P || P <- PosInfo, lists:keymember(P#formation_pos.id, #partner.id, PList)] of
            [] -> {Acc, Acc2, SpriteFormationType};
            NewPosInfo ->
                {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, SpriteFormationType, Order),
                DefenseT = [to_arena_elite_partner(Pos, lists:keyfind(PartnerId, #partner.id, PList)) || #formation_pos{pos = Pos, id = PartnerId} <- NewPosInfo],
                {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} =  hallows_lib:get_hallows_info2(R, HallowsId),
                PowerT = lists:sum([PowerTemp || #arena_partners_info{power = PowerTemp} <- DefenseT]),
                HallowRefine = hallows_lib:get_hallows_refine(R, HallowsId),
                Extra = [{?arena_elite_rival_defense_hallows_refine, HallowRefine}, {?arena_elite_rival_defense_sprite_info, {SpriteLev, SpriteBreak, SpriteAttr, Sprites}}],
                Type =
                    #arena_elite_rival_defense{
                        order = Order,
                        formation_type = FormationType,
                        hallows_id = HallowsId,
                        hallows_lev = HallowsLev,
                        hallows_skill_lev = HallowsSkillLev,
                        partner_infos = DefenseT,
                        hallows_look_id = HallowsLookId,
                        hallows_all_look_ids = HallowsLookIds,
                        hallows_lucky = HallowsLucky,
                        hallows_seal = HallowsSeal,
                        extra = Extra
                    },
                {[Type|Acc], Acc2 + PowerT, SpriteFormationType}
        end
          end,
    {NormalDefens2, NormalPower, _} = lists:foldl(Fun, {[], 0, ?FORMATION_SYS_TYPE_ARENA_ELITE_NORMAL}, NormalDefens),
    {KingDefens2, KingPower, _} = lists:foldl(Fun, {[], 0, ?FORMATION_SYS_TYPE_ARENA_ELITE_KING}, KingDefens),
    {NormalDefens2, NormalPower, KingDefens2, KingPower}.

get_defens(Role = #role{m_arena_elite = #m_arena_elite{defens = Defens}}, Type) ->
    case lists:keyfind(Type, #m_arena_elite_defens.type, Defens) of
        #m_arena_elite_defens{formations = Formations} ->
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            case [1 || E <- PushFormations, element(3, E) =/= []] of
                [_ | _] -> PushFormations;
                _ ->
                    #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),
                    Formations1 = [{1, FormationType, PosInfo, HallowsId}],
                    PushFormations1 = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations1],
                    PushFormations1
            end;
        _ when Type == ?m_arena_elite_defens_normal ->
            #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),
            Formations = [{1, FormationType, PosInfo, HallowsId}],
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            PushFormations;
        _ ->
            Formations = get_defens(Role, ?m_arena_elite_defens_normal),
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            PushFormations
    end.

to_arena_elite_partner(Pos, P) ->
    #arena_partners_info{
        pos = Pos
        ,id = P#partner.id
        ,bid = P#partner.bid
        ,lev = P#partner.lev
        ,star = P#partner.star
        ,break_lev = P#partner.break_lev
        ,dower_skill = P#partner.dower_skill
        ,power = P#partner.power
        ,attr = P#partner.all_attr
        ,set_skill = P#partner.set_skills
        ,extra = [{?FIGHT_OBJECT_EXTRA_SKIN, P#partner.use_skin}]
    }.
to_arena_role(R = #role{m_look = #m_look{use_id = UseId}, guild_bag = #guild_bag{id = Gid, name = GName},
    m_arena_elite = #m_arena_elite{lev = EliteLev, score = Score}, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, NormalDefens, KingDefens) ->
    Defense = [{?m_arena_elite_defens_normal, NormalDefens}, {?m_arena_elite_defens_king, KingDefens}],
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(R),
    #arena_elite_role{
        id = R#role.id
        ,name = R#role.name
        ,lev = R#role.lev
        ,sex = R#role.sex
        ,gid = Gid
        ,gname = GName
        ,face = R#role.face_id
        ,score = arena_elite_data:get_all_score(EliteLev) + Score
        ,elite_lev = EliteLev
        ,look_id = UseId
        ,defense = Defense
        ,manifesto = arena_elite_manifesto:get_manifesto(R)

        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
        ,break_groups = BreakGroups
    }.