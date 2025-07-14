%%----------------------------------------------------
%% 录像处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(replay_hall).
-export([
    push_base/1
    ,convert/4
    ,calc_replay_info/2
    ,list_role/2
    ,list/5
    ,like/4
    ,collect/5
    ,share/5
    ,inc_play/1
    ,inc_play/2
    ,get_partner/5
    ,push_say_replay/7
]).
-include("common.hrl").
-include("role.hrl").
-include("replay_hall.hrl").
-include("arena.hrl").
-include("arena_champion.hrl").
-include("arena_peak_champion.hrl").
-include("combat.hrl").
-include("guild_war.hrl").
-include("var.hrl").
-include("guild.hrl").
-include("say.hrl").
-include("sky_ladder.hrl").
-include("arena_elite.hrl").
-include("trigger.hrl").
-include("sprite.hrl").
-include("formation.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 基本信息
-spec push_base(#role{}) -> ok.
push_base(Role) ->
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    LikeNum = length(LikeL),
    sys_conn:pack_send(19906, {LikeNum}),
    ok.

%% @doc 录像数据抽取转换
-spec convert(#replay_info{}, a | b, tuple(), #{}) -> #replay_info{}.
convert(Replay = #replay_info{ext = ReplayExt}, a, R = #role{id = RoleId, name = Name, lev = Lev, face_id = Face, power = Power}, Ext) ->
    NewType =
        case maps:get(type, Ext, false) of
            Type when is_integer(Type) ->
                Type;
            _ ->
                ?FORMATION_SYS_TYPE_CHAPTER
        end,
    NewRound =
        case maps:get(round, Ext, false) of
            Round when is_integer(Round) ->
                Round;
            _ ->
                1
        end,
    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, NewType, NewRound),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(R),
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{a_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      a_rid = RoleId
      ,a_name = Name
      ,a_lev = Lev
      ,a_face = Face
      ,a_power = maps:get(power, Ext, Power)
      ,a_formation_type = maps:get(formation_type, Ext, 1)
      ,a_camp_type = maps:get(camp_type, Ext, 0)
      ,a_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(a_sprite_info, 1, ReplayExt, {a_sprite_info, {SpriteLev, Sprites}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, b, R = #role{id = RoleId, name = Name, lev = Lev, face_id = Face, power = Power}, Ext) ->
    NewType =
        case maps:get(type, Ext, false) of
            Type when is_integer(Type) ->
                Type;
            _ ->
                ?FORMATION_SYS_TYPE_CHAPTER
        end,
    NewRound =
        case maps:get(round, Ext, false) of
            Round when is_integer(Round) ->
                Round;
            _ ->
                1
        end,
    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, NewType, NewRound),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(R),
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      b_rid = RoleId
      ,b_name = Name
      ,b_lev = Lev
      ,b_face = Face
      ,b_power = maps:get(power, Ext, Power)
      ,b_formation_type = maps:get(formation_type, Ext, 1)
      ,b_camp_type = maps:get(camp_type, Ext, 0)
      ,b_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {SpriteLev, Sprites}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, a, R = #role_robot{id = RoleId, name = Name, lev = Lev, face_id = Face, power = Power, face_update_time = FaceUpdateTime, face_file = FaceFile}, Ext) ->
    NewType =
        case maps:get(type, Ext, false) of
            Type when is_integer(Type) ->
                Type;
            _ ->
                ?FORMATION_SYS_TYPE_CHAPTER
        end,
    NewRound =
        case maps:get(round, Ext, false) of
            Round when is_integer(Round) ->
                Round;
            _ ->
                1
        end,
    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, NewType, NewRound),
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{a_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      a_rid = RoleId
      ,a_name = Name
      ,a_lev = Lev
      ,a_face = Face
      ,a_power = maps:get(power, Ext, Power)
      ,a_formation_type = maps:get(formation_type, Ext, 1)
      ,a_camp_type = maps:get(camp_type, Ext, 0)
      ,a_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(a_sprite_info, 1, ReplayExt, {a_sprite_info, {SpriteLev, Sprites}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, b, R = #role_robot{id = RoleId, name = Name, lev = Lev, face_id = Face, power = Power, face_update_time = FaceUpdateTime, face_file = FaceFile}, Ext) ->
    NewType =
        case maps:get(type, Ext, false) of
            Type when is_integer(Type) ->
                Type;
            _ ->
                ?FORMATION_SYS_TYPE_CHAPTER
        end,
    NewRound =
        case maps:get(round, Ext, false) of
            Round when is_integer(Round) ->
                Round;
            _ ->
                1
        end,
    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, NewType, NewRound),
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      b_rid = RoleId
      ,b_name = Name
      ,b_lev = Lev
      ,b_face = Face
      ,b_power = maps:get(power, Ext, Power)
      ,b_formation_type = maps:get(formation_type, Ext, 1)
      ,b_camp_type = maps:get(camp_type, Ext, 0)
      ,b_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {SpriteLev, Sprites}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, b, #arena_f{id = RoleId, name = Name, lev = Lev, face = Face, power = Power, face_update_time = FaceUpdateTime, face_file = FaceFile}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      b_rid = RoleId
      ,b_name = Name
      ,b_lev = Lev
      ,b_face = Face
      ,b_power = maps:get(power, Ext, Power)
      ,b_formation_type = maps:get(formation_type, Ext, 1)
      ,b_camp_type = maps:get(camp_type, Ext, 0)
      ,b_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {maps:get(sprite_lev, Ext, 0), maps:get(sprites, Ext, [])}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, a, #champion_pk{a_id = RoleId, a_name = Name, a_lev = Lev, a_face = Face, a_face_update_time = FaceUpdateTime, a_face_file = FaceFile, a_power = Power, a_sprite_lev = SpriteLev, a_sprites = Sprites}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{a_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      a_rid = RoleId
      ,a_name = Name
      ,a_lev = Lev
      ,a_face = Face
      ,a_power = maps:get(power, Ext, Power)
      ,a_formation_type = maps:get(formation_type, Ext, 1)
      ,a_camp_type = maps:get(camp_type, Ext, 0)
      ,a_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(a_sprite_info, 1, ReplayExt, {a_sprite_info, {SpriteLev, Sprites}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, b, #champion_pk{b_id = RoleId, b_name = Name, b_lev = Lev, b_face = Face, b_face_update_time = FaceUpdateTime, b_face_file = FaceFile, b_power = Power, b_sprite_lev = SpriteLev, b_sprites = Sprites}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      b_rid = RoleId
      ,b_name = Name
      ,b_lev = Lev
      ,b_face = Face
      ,b_power = maps:get(power, Ext, Power)
      ,b_formation_type = maps:get(formation_type, Ext, 1)
      ,b_camp_type = maps:get(camp_type, Ext, 0)
      ,b_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {SpriteLev, Sprites}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, a, #peak_champion_pk{a_id = RoleId, a_name = Name, a_lev = Lev, a_face = Face, a_face_update_time = FaceUpdateTime, a_face_file = FaceFile, a_power = Power, a_sprite_lev = SpriteLev, a_sprites = Sprites}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{a_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      a_rid = RoleId
      ,a_name = Name
      ,a_lev = Lev
      ,a_face = Face
      ,a_power = maps:get(power, Ext, Power)
      ,a_formation_type = maps:get(formation_type, Ext, 1)
      ,a_camp_type = maps:get(camp_type, Ext, 0)
      ,a_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(a_sprite_info, 1, ReplayExt, {a_sprite_info, {SpriteLev, Sprites}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, b, #peak_champion_pk{b_id = RoleId, b_name = Name, b_lev = Lev, b_face = Face, b_face_update_time = FaceUpdateTime, b_face_file = FaceFile, b_power = Power, b_sprite_lev = SpriteLev, b_sprites = Sprites}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      b_rid = RoleId
      ,b_name = Name
      ,b_lev = Lev
      ,b_face = Face
      ,b_power = maps:get(power, Ext, Power)
      ,b_formation_type = maps:get(formation_type, Ext, 1)
      ,b_camp_type = maps:get(camp_type, Ext, 0)
      ,b_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {SpriteLev, Sprites}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, a, #champion_32_pk{id = RoleId, name = Name, lev = Lev, face = Face, max_power = Power, face_update_time = FaceUpdateTime, face_file = FaceFile}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{a_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
        a_rid = RoleId
        ,a_name = Name
        ,a_lev = Lev
        ,a_face = Face
        ,a_power = maps:get(power, Ext, Power)
        ,a_formation_type = maps:get(formation_type, Ext, 1)
        ,a_camp_type = maps:get(camp_type, Ext, 0)
        ,a_rank = maps:get(rank, Ext, 0)
        ,ext = lists:keystore(a_sprite_info, 1, ReplayExt, {a_sprite_info, {maps:get(sprite_lev, Ext, 0), maps:get(sprites, Ext, [])}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, b, #champion_32_pk{id = RoleId, name = Name, lev = Lev, face = Face, face_update_time = FaceUpdateTime, face_file = FaceFile, max_power = Power}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
        b_rid = RoleId
        ,b_name = Name
        ,b_lev = Lev
        ,b_face = Face
        ,b_power = maps:get(power, Ext, Power)
        ,b_formation_type = maps:get(formation_type, Ext, 1)
        ,b_camp_type = maps:get(camp_type, Ext, 0)
        ,b_rank = maps:get(rank, Ext, 0)
        ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {maps:get(sprite_lev, Ext, 0), maps:get(sprites, Ext, [])}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, b, #guild_war_role{id = RoleId, name = Name, lev = Lev, face = Face, power = Power, face_update_time = FaceUpdateTime, face_file = FaceFile}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
      b_rid = RoleId
      ,b_name = Name
      ,b_lev = Lev
      ,b_face = Face
      ,b_power = maps:get(power, Ext, Power)
      ,b_formation_type = maps:get(formation_type, Ext, 1)
      ,b_camp_type = maps:get(camp_type, Ext, 0)
      ,b_rank = maps:get(rank, Ext, 0)
      ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {maps:get(sprite_lev, Ext, 0), maps:get(sprites, Ext, [])}}) ++ FaceInfo
     };
convert(Replay = #replay_info{ext = ReplayExt}, b, #sky_ladder_f{id = RoleId, name = Name, lev = Lev, face = Face, power = Power, face_update_time = FaceUpdateTime, face_file = FaceFile}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
        b_rid = RoleId
        ,b_name = Name
        ,b_lev = Lev
        ,b_face = Face
        ,b_power = maps:get(power, Ext, Power)
        ,b_formation_type = maps:get(formation_type, Ext, 1)
        ,b_camp_type = maps:get(camp_type, Ext, 0)
        ,b_rank = maps:get(rank, Ext, 0)
        ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {maps:get(sprite_lev, Ext, 0), maps:get(sprites, Ext, [])}}) ++ FaceInfo
    };
convert(Replay = #replay_info{ext = ReplayExt}, b, #arena_elite_role{id = RoleId, name = Name, lev = Lev, face = Face, power = Power, face_update_time = FaceUpdateTime, face_file = FaceFile}, Ext) ->
    FaceInfo = util:if_true(FaceUpdateTime > 0, [{b_face, {FaceUpdateTime, FaceFile}}], []),
    Replay#replay_info{
        b_rid = RoleId
        ,b_name = Name
        ,b_lev = Lev
        ,b_face = Face
        ,b_power = maps:get(power, Ext, Power)
        ,b_formation_type = maps:get(formation_type, Ext, 1)
        ,b_camp_type = maps:get(camp_type, Ext, 0)
        ,b_rank = maps:get(rank, Ext, 0)
        ,ext = lists:keystore(b_sprite_info, 1, ReplayExt, {b_sprite_info, {maps:get(sprite_lev, Ext, 0), maps:get(sprites, Ext, [])}}) ++ FaceInfo
    }.


%% 录像大厅数据更新
calc_replay_info(Combat = #combat{replay_info = ReplayInfo = #replay_info{ext = Ext}, type = CombatType}, Ret) ->
    Fun = fun(Pos, {AccList, AccPower}) ->
        case combat_dict:object(Pos) of
            #fight_object{replay = R, hp = Hp, hp_max = HpMax, fight_attr = #attr{atk = Atk}, guild_break_power = AddPower} ->
                {[R#replay_partner{hurt = combat_dict:get_hurt(Pos), curt = combat_dict:get_curt(Pos), behurt = combat_dict:get_be_hurt(Pos),
                    pos = combat_target:logic_pos(Pos), hp = Hp, hp_max = HpMax, atk = Atk} | AccList], AddPower + AccPower};
            _ -> {AccList, AccPower}
        end
    end,
    MaxActionCount = combat_type_data:get_max_action_count(combat_dict:combat_type()),
    Round = min(combat_dict:action_count(), MaxActionCount),
    {APlist, APAddPower} = lists:foldl(Fun, {[], 0}, combat_dict:all_a()),
    {BPlist, BPAddPower} = lists:foldl(Fun, {[], 0}, combat_dict:all_b()),
    APower = lists:sum([Power || #replay_partner{power = Power} <- APlist]),
    BPower = lists:sum([Power || #replay_partner{power = Power} <- BPlist]),
    Ext1 = lists:keystore(a_add_power, 1, Ext, {a_add_power, APAddPower}),
    NewExt = lists:keystore(b_add_power, 1, Ext1, {b_add_power, BPAddPower}),
    Combat#combat{replay_info = ReplayInfo#replay_info{combat_type = CombatType, round = Round, ret = Ret, a_camp_type = combat_dict:get_group_halo(?COMBAT_GROUP_A),
        b_camp_type = combat_dict:get_group_halo(?COMBAT_GROUP_B), a_plist = APlist, b_plist = BPlist, a_power = APower, b_power = BPower, time = date:unixtime(), ext = NewExt}};
calc_replay_info(Combat, _Winner) ->
    Combat.

%% @doc 个人录像信息
-spec list_role(#role{}, pos_integer()) -> list().
list_role(Role = #role{id = RoleId}, Type = ?replay_type_role_collect) ->
    #replay_role{list = L} = replay_hall_lib:get_role_replay({RoleId, Type}),
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    to_cli(lists:reverse(lists:sort(L)), LikeL, L, []);
list_role(Role = #role{id = RoleId}, Type) ->
    #replay_role{list = L} = replay_hall_lib:get_role_replay({RoleId, Type}),
    #replay_role{list = Collects} = replay_hall_lib:get_role_replay({RoleId, ?replay_type_role_collect}),
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    to_cli(L, LikeL, Collects, []).

to_cli([], _LikeL, _Collects, L) ->
    lists:reverse(L);
to_cli([Id | T], LikeL, Collects, L) ->
    case replay_hall_lib:get_replay_info(Id) of
        {ok, R = #replay_info{id = {ReplayId, ReplaySid}, ext = ReplayExt, combat_type = CombatType, sec_type = SecType, a_plist = APlist, b_plist = BPlist}} ->  %% 兼容跨服情况
            APlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- APlist],
            BPlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext}  <- BPlist],
            CliExt = to_cli_ext(ReplayExt),
            CliExt2 = case CombatType of
                      ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION -> [{?replay_info_ext_1, 0, ReplaySid, []} | CliExt];
                      _ -> CliExt
                  end,
            NewR = R#replay_info{id = ReplayId, a_plist = APlist1, b_plist = BPlist1, ext = CliExt2},
            Name = sec_type_name(CombatType, SecType),
            Flag = util:if_true(lists:member(Id, LikeL), ?true, ?false),
            IsCollect = util:if_true(lists:member(Id, Collects), ?true, ?false),
            {AFaceUpdateTime, AFaceFile} = list_util:keyfind(a_face, ReplayExt, {0, <<>>}),
            {BFaceUpdateTime, BFaceFile} = list_util:keyfind(b_face, ReplayExt, {0, <<>>}),
            Data = {Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, NewR},
            to_cli(T, LikeL, Collects, [Data | L]);
        {ok, R = #replay_info{combat_type = CombatType, ext = ReplayExt, sec_type = SecType, a_plist = APlist, b_plist = BPlist}} ->
            APlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- APlist],
            BPlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- BPlist],
            CliExt = to_cli_ext(ReplayExt),
            NewR = R#replay_info{a_plist = APlist1, b_plist = BPlist1, ext = CliExt},
            Name = sec_type_name(CombatType, SecType),
            Flag = util:if_true(lists:member(Id, LikeL), ?true, ?false),
            IsCollect = util:if_true(lists:member(Id, Collects), ?true, ?false),
            {AFaceUpdateTime, AFaceFile} = list_util:keyfind(a_face, ReplayExt, {0, <<>>}),
            {BFaceUpdateTime, BFaceFile} = list_util:keyfind(b_face, ReplayExt, {0, <<>>}),
            Data = {Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, NewR},
            to_cli(T, LikeL, Collects, [Data | L]);
        _ ->
            to_cli(T, LikeL, Collects, L) 
    end.
to_cli_ext(ReplayExt) ->
    {ASpriteLev, ASprites} = list_util:keyfind(a_sprite_info, ReplayExt, {0, []}),
    {BSpriteLev, BSprites} = list_util:keyfind(b_sprite_info, ReplayExt, {0, []}),
    AAddPower = list_util:keyfind(a_add_power, ReplayExt, 0),
    BAddPower = list_util:keyfind(b_add_power, ReplayExt, 0),
    [
        {?replay_info_ext_a_sprite_lev, ASpriteLev, <<>>, []}
        ,{?replay_info_ext_a_sprites, 0, <<>>, ASprites}
        ,{?replay_info_ext_b_sprite_lev, BSpriteLev, <<>>, []}
        ,{?replay_info_ext_b_sprites, 0, <<>>, BSprites}
        ,{?replay_info_ext_a_add_power, AAddPower, <<>>, []}
        ,{?replay_info_ext_b_add_power, BAddPower, <<>>, []}
    ].
sec_type_name(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, 6401) -> ?T("周冠军赛-64强");
sec_type_name(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, 6402) -> ?T("周冠军赛-32强");
sec_type_name(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, 6403) -> ?T("周冠军赛-16强");
sec_type_name(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, 801) -> ?T("周冠军赛-8强");
sec_type_name(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, 802) -> ?T("周冠军赛-半决赛");
sec_type_name(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, 803) -> ?T("周冠军赛-决赛");
sec_type_name(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, _) -> ?T("周冠军赛-选拔赛");

sec_type_name(?COMBAT_TYPE_ARENA_CHAMPION, 3201) -> ?T("冠军赛-32强");
sec_type_name(?COMBAT_TYPE_ARENA_CHAMPION, 3202) -> ?T("冠军赛-16强");
sec_type_name(?COMBAT_TYPE_ARENA_CHAMPION, 3203) -> ?T("冠军赛-8强赛");
sec_type_name(?COMBAT_TYPE_ARENA_CHAMPION, 401) -> ?T("冠军赛-半决赛");
sec_type_name(?COMBAT_TYPE_ARENA_CHAMPION, 402) -> ?T("冠军赛-决赛");
sec_type_name(?COMBAT_TYPE_ARENA_CHAMPION, _) -> ?T("冠军赛-选拔赛");
sec_type_name(?COMBAT_TYPE_ARENA, _) -> ?T("竞技场");
sec_type_name(?COMBAT_TYPE_PK, _) -> ?T("切磋");
sec_type_name(?COMBAT_TYPE_GUILD_WAR, _) -> ?T("公会战");
sec_type_name(?COMBAT_TYPE_SKY_LADDER, _) -> ?T("跨服天梯");
sec_type_name(?COMBAT_TYPE_ARENA_ELITE, _) -> ?T("段位赛-常规赛");
sec_type_name(_CombatType, _) -> <<>>.

%% 计算排序评分
calc_sort_score(#replay_info{id = Id, play = Play, a_power = APower, b_power = BPower, ret = Ret, a_plist = APlist, b_plist = BPlist}) ->
    BaseVal = video_data:get_const(video_base_weight),
    PlayVal = util:if_true(Play >= video_data:get_const(play_weight_condition), video_data:get_const(play_weight_increase), 0),
    PowerVal = util:if_true(abs(APower - BPower) / max(APower, BPower) < video_data:get_const(battlenum_weight_condition), video_data:get_const(battlenum_weight_increase), 0),
    PartnerVal = case game_lib:server_open_time(day) =< video_data:get_const(open_time) of
        true -> %% 开服指定时间内 胜利方存在指定英雄 则优先显示
            PList = case Ret of 
                0 -> [];
                1 -> APlist;
                _ -> BPlist 
            end,
            case [1 || #replay_partner{bid = PBid} <- PList, lists:member(PBid, video_data:get_const(hero_add_weight_condition))] of 
                [] -> 0;
                _ -> video_data:get_const(hero_add_weight) 
            end;
        _ -> 0 
    end,
    ?DEBUG("calc_sort_score===~w ", [{Id, BaseVal, PlayVal, PowerVal, PartnerVal}]),
    BaseVal + PlayVal + PowerVal + PartnerVal.

%% 计算新英雄录像排序评分
calc_new_sort_score(#replay_info{play = Play, a_power = APower, b_power = BPower}) ->
    BaseVal = video_data:get_const(nh_video_base_weight),
    PlayVal = util:if_true(Play >= video_data:get_const(nh_play_weight_condition), video_data:get_const(nh_play_weight_increase), 0),
    PowerVal = util:if_true(abs(APower - BPower) / max(APower, BPower) < video_data:get_const(nh_battlenum_weight_condition), video_data:get_const(nh_battlenum_weight_increase), 0),
    BaseVal + PlayVal + PowerVal.

%% @doc 全服录像信息
-spec list(#role{}, Type::pos_integer(), CondType::pos_integer(), Start::pos_integer(), Num::pos_integer()) -> tuple().
list(Role = #role{id = RoleId}, Type = ?replay_type_new_partner, CondType, Start, Num) ->
    #replay_role{list = L} = replay_hall_lib:get_role_replay(?replay_type_new_partner),
    Len = length(L),
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    #replay_role{list = Collects} = replay_hall_lib:get_role_replay({RoleId, ?replay_type_role_collect}),
    ?DEBUG("list_replay type=~w cond_type=~w start=~w num=~w len=~w", [Type, CondType, Start, Num, Len]),
    DataL0 = to_cli(L, LikeL, Collects, []),
%%    DataL1 = [{calc_new_sort_score(R), Name, Flag, IsCollect, R} || {Name, Flag, IsCollect, R} <- DataL0],
    DataL1 = [{calc_new_sort_score(R), Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, R} || {Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, R} <- DataL0],
    SortDataL = util:keys_sort([1], DataL1),
    DataL = [{Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, R} || {_, Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, R} <- SortDataL],
    {Type, CondType, Start, Num, Len, DataL};
list(Role = #role{id = RoleId}, Type = ?replay_type_hot, CondType, Start, Num) ->
    #replay_role{list = L} = replay_hall_lib:get_role_replay(?replay_type_hot),
    Map = 
    case L of 
        [M] -> M;
        [] -> #{} 
    end,
    HotL = maps:get(list, Map, []),
    L2 = [Id || {Id, _} <- HotL],
    Len = length(L2),
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    #replay_role{list = Collects} = replay_hall_lib:get_role_replay({RoleId, ?replay_type_role_collect}),
    ?DEBUG("list_replay type=~w cond_type=~w start=~w num=~w len=~w", [Type, CondType, Start, Num, Len]),
    DataL0 = to_cli(L2, LikeL, Collects, []),
    DataL1 = [{calc_sort_score(R), Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, R} || {Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, R} <- DataL0],
    SortDataL = util:keys_sort([1], DataL1),
    ?DEBUG("list_replay type=~w cond_type=~w start=~w num=~w len=~w ~w", [Type, CondType, Start, Num, Len, [element(1,I) || I<- SortDataL]]),
    DataL = [{Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, R} || {_, Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, R} <- SortDataL],
    {Type, CondType, Start, Num, Len, DataL};
list(Role = #role{id = RoleId}, Type, CondType, Start, Num) ->
    L1 = 
    case get({srv_replay_list, Type, CondType}) of 
        L0 = [_ | _] when Start > 1 -> L0;
        _ ->
            Ms = 
            case {Type, CondType} of 
                {?replay_type_pk, 1} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_pk, a_lev = AVal, b_lev = BVal}) when AVal > 150 orelse BVal > 150 -> ReplayId end);
                {?replay_type_pk, 2} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_pk, a_lev = AVal, b_lev = BVal}) when (AVal > 100 andalso AVal =< 150) orelse (BVal > 100 andalso BVal =< 150) -> ReplayId end);
                {?replay_type_pk, 3} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_pk, a_lev = AVal, b_lev = BVal}) when (AVal > 50 andalso AVal =< 100) orelse (BVal > 50 andalso BVal =< 100) -> ReplayId end);
                {?replay_type_pk, 4} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_pk, a_lev = AVal, b_lev = BVal}) when AVal =< 50 orelse BVal =< 50 -> ReplayId end);
                {?replay_type_arena, 1} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena, a_cond_val = AVal, b_cond_val = BVal}) when (AVal > 0 andalso AVal =< 10) orelse (BVal > 0 andalso BVal =< 10) -> ReplayId end);
                {?replay_type_arena, 2} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena, a_cond_val = AVal, b_cond_val = BVal}) when (AVal > 10 andalso AVal =< 50) orelse (BVal > 10 andalso BVal =< 50) -> ReplayId end);
                {?replay_type_arena, 3} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena, a_cond_val = AVal, b_cond_val = BVal}) when (AVal > 50 andalso AVal =< 100) orelse (BVal > 50 andalso BVal =< 100) -> ReplayId end);
                {?replay_type_arena, 4} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena, a_cond_val = AVal, b_cond_val = BVal}) when (AVal == 0 orelse AVal > 100) orelse (BVal =:= 0 orelse BVal > 100) -> ReplayId end);
                {?replay_type_arena_champion, 1} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_champion, sec_type = 402}) -> ReplayId end);
                {?replay_type_arena_champion, 2} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_champion, sec_type = 401}) -> ReplayId end);
                {?replay_type_arena_champion, 3} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_champion, sec_type = 3203}) -> ReplayId end);
                {?replay_type_arena_champion, 4} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_champion, sec_type = 3202}) -> ReplayId end);
                {?replay_type_arena_champion, 5} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_champion, sec_type = 3201}) -> ReplayId end);
                {?replay_type_arena_champion, 6} -> 
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_champion, sec_type = SecType}) when SecType < 200 -> ReplayId end);

                {?replay_type_arena_cluster_champion, 1} ->
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_cluster_champion, sec_type = 803}) -> ReplayId end);
                {?replay_type_arena_cluster_champion, 2} ->
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_cluster_champion, sec_type = 802}) -> ReplayId end);
                {?replay_type_arena_cluster_champion, 3} ->
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_cluster_champion, sec_type = 801}) -> ReplayId end);
                {?replay_type_arena_cluster_champion, 4} ->
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_cluster_champion, sec_type = 6403}) -> ReplayId end);
                {?replay_type_arena_cluster_champion, 5} ->
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_cluster_champion, sec_type = 6402}) -> ReplayId end);
                {?replay_type_arena_cluster_champion, 6} ->
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_cluster_champion, sec_type = 6401}) -> ReplayId end);
                {?replay_type_arena_cluster_champion, 7} ->
                    ets:fun2ms(fun(#replay{id = ReplayId, type = ?replay_type_arena_cluster_champion, sec_type = SecType}) when SecType < 200 -> ReplayId end);
                _ ->  
                    ets:fun2ms(fun(#replay{id = ReplayId, type = Type1}) when Type =:= Type1 -> ReplayId end)
            end,
            L0 = lists:reverse(lists:sort(ets:select(replay, Ms))),
            put({srv_replay_list, Type, CondType}, L0),
            L0 
    end,
    L2 = lists:sublist(L1, max(1, Start), min(50, Num)),
    Len = length(L1),
    ?DEBUG("list_replay type=~w cond_type=~w start=~w num=~w len=~w", [Type, CondType, Start, Num, Len]),
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    #replay_role{list = Collects} = replay_hall_lib:get_role_replay({RoleId, ?replay_type_role_collect}),
    DataL = to_cli(L2, LikeL, Collects, []),
    {Type, CondType, Start, Num, Len, DataL}.

%% @doc 点赞处理
-spec like(#role{}, Id::pos_integer(), SrvId::bitstring(), CombatType::pos_integer()) -> {false, binary()} | {ok, #role{}}.
like(Role, ReplayId, SrvId, ?COMBAT_TYPE_SKY_LADDER) ->
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    Max = video_data:get_const(likes_limit),
    Id = {ReplayId, SrvId},
    case lists:member(Id, LikeL) of
        true ->
            {false, ?T("今天已点赞过该录像")};
        _ when length(LikeL) >= Max ->
            {false, ?T("今天点赞次数已用完")};
        _ ->
            Tab = combat_replay_mgr:replay_info_tab(Id),
            case ets:member(Tab, Id) of
                true ->
                    Items = video_data:get_const(likes_reward),
                    GL = format:val_to_gain(Items, replay_like),
                    case role_gain:do(Role, GL) of
                        {ok, Role1} ->
                            Msg1 = format:gain_text(GL, Role1),
                            notice:alert(Role1, color:msg(?T("点赞成功，~ts"), [Msg1])),
                            ets:update_counter(Tab, Id, {#replay_info.like, 1}),
                            NRole = var:set_var(Role1, day, ?var_day_replay_like, [Id | LikeL]),
                            push_base(NRole),
                            NewRole = role_trigger:fire(#evt_replay_hall_like{}, NRole),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("点赞失败")}
                    end;
                _ ->
                    like(Role, ReplayId, SrvId, ?COMBAT_TYPE_TEST)  %% 兼容跨服天梯老数据，只在本服存了replay_id作为Id的版本
            end
    end;
like(Role, ReplayId, SrvId, ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION) ->
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    Max = video_data:get_const(likes_limit),
    Id = {ReplayId, SrvId},
    case lists:member(Id, LikeL) of
        true ->
            {false, ?T("今天已点赞过该录像")};
        _ when length(LikeL) >= Max ->
            {false, ?T("今天点赞次数已用完")};
        _ ->
            Tab = combat_replay_mgr:replay_info_tab(Id),
            case ets:member(Tab, Id) of
                true ->
                    Items = video_data:get_const(likes_reward),
                    GL = format:val_to_gain(Items, replay_like),
                    case role_gain:do(Role, GL) of
                        {ok, Role1} ->
                            Msg1 = format:gain_text(GL, Role1),
                            notice:alert(Role1, color:msg(?T("点赞成功，~ts"), [Msg1])),
                            ets:update_counter(Tab, Id, {#replay_info.like, 1}),
                            NRole = var:set_var(Role1, day, ?var_day_replay_like, [Id | LikeL]),
                            push_base(NRole),
                            NewRole = role_trigger:fire(#evt_replay_hall_like{}, NRole),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("点赞失败")}
                    end;
                _ ->
                    {false, ?T("录像信息不存在")}
            end
    end;
%%like(#role{id = {_, SrvId}}, _, ReplaySrvId, _) when SrvId =/= ReplaySrvId->
%%    {false, ?T("跨服录像无法点赞")};
like(Role, Id, _, _) ->
    LikeL =  var:get_var(Role, day, ?var_day_replay_like, []),
    Max = video_data:get_const(likes_limit),
    case lists:member(Id, LikeL) of 
        true ->
            {false, ?T("今天已点赞过该录像")};
        _ when length(LikeL) >= Max ->
            {false, ?T("今天点赞次数已用完")};
        _ ->
            Tab = combat_replay_mgr:replay_info_tab(Id),
            case ets:member(Tab, Id) of 
                true ->
                    Items = video_data:get_const(likes_reward),
                    GL = format:val_to_gain(Items, replay_like),
                    case role_gain:do(Role, GL) of
                        {ok, Role1} ->
                            Msg1 = format:gain_text(GL, Role1),
                            notice:alert(Role1, color:msg(?T("点赞成功，~ts"), [Msg1])),
                            ets:update_counter(Tab, Id, {#replay_info.like, 1}),
                            NRole = var:set_var(Role1, day, ?var_day_replay_like, [Id | LikeL]),
                            push_base(NRole),
                            NewRole = role_trigger:fire(#evt_replay_hall_like{}, NRole),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("点赞失败")}
                    end;
                _ ->
                    {false, ?T("录像信息不存在")}
            end 
    end.

%% @doc 收集处理
-spec collect(#role{}, Id::pos_integer(), Collect::0..1, SrvId::bitstring(), CombatType::pos_integer()) -> {false, binary()} | {ok, #role{}}.
collect(Role = #role{id = RoleId}, ReplayId, Collect, SrvId, CombatType) when CombatType == ?COMBAT_TYPE_SKY_LADDER orelse CombatType == ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION ->
    Replay = #replay_role{list = List} = replay_hall_lib:get_role_replay({RoleId, ?replay_type_role_collect}),
    Max = video_data:get_const(self_collection_limit),
    Id = {ReplayId, SrvId},
    Tab = combat_replay_mgr:replay_info_tab(Id),
    Flag = ets:member(Tab, Id),
    case lists:member(Id, List) of
        _ when Collect =:= ?true andalso length(List) >= Max ->
            {false, ?T("录像收藏已达上限")};
        _ when Flag =:= false ->
            case lists:member(ReplayId, List) of
                true ->
                    NewReplay = Replay#replay_role{list = List -- [ReplayId]},
                    combat_replay_mgr:dec_replay_reference(ReplayId),
                    d_ets_lib:save_ets(replay_role, NewReplay),
                    ets:update_counter(Tab, ReplayId, {#replay_info.collect, -1}),
                    {ok, Role};
                _ ->
                    {false, ?T("录像已失效")}
            end;
        true when Collect =:= ?true ->
            {false, ?T("录像已收藏")};
        false when Collect =:= ?false ->
            {false, ?T("没有收藏该录像")};
        true when Collect =:= ?false ->
            NewReplay = Replay#replay_role{list = List -- [Id]},
            cluster_lib:cast(SrvId, combat_replay_mgr, dec_cluster_replay_reference, [Id]),
            d_ets_lib:save_ets(replay_role, NewReplay),
            ets:update_counter(Tab, Id, {#replay_info.collect, -1}),
            {ok, Role};
        false when Collect =:= ?true ->
            NewReplay = Replay#replay_role{list = [Id | List]},
            cluster_lib:cast(SrvId, combat_replay_mgr, acc_replay_reference, [ReplayId]),
            ets:update_counter(Tab, Id, {#replay_info.collect, 1}),
            d_ets_lib:save_ets(replay_role, NewReplay),
            {ok, Role};
        _ ->
            {false, ?T("参数错误")}
    end;
collect(#role{id = {_, SrvId}}, _, _, ReplaySrvId, _) when SrvId =/= ReplaySrvId->
    {false, ?T("跨服录像无法收藏")};
collect(Role = #role{id = RoleId}, Id, Collect, _, _) ->
    Replay = #replay_role{list = List} = replay_hall_lib:get_role_replay({RoleId, ?replay_type_role_collect}), 
    Max = video_data:get_const(self_collection_limit),
    case lists:member(Id, List) of
        _ when Collect =:= ?true andalso length(List) >= Max ->
            {false, ?T("录像收藏已达上限")};
        true when Collect =:= ?true ->
            {false, ?T("录像已收藏")};
        false when Collect =:= ?false ->
            {false, ?T("没有收藏该录像")};
        true when Collect =:= ?false ->
            NewReplay = Replay#replay_role{list = List -- [Id]},
            replay_hall_lib:get_replay_info(Id),
            combat_replay_mgr:dec_replay_reference(Id),
            d_ets_lib:save_ets(replay_role, NewReplay),
            Tab = combat_replay_mgr:replay_info_tab(Id),
            ets:update_counter(Tab, Id, {#replay_info.collect, -1}),
            {ok, Role};
        false when Collect =:= ?true ->
            Tab = combat_replay_mgr:replay_info_tab(Id),
            case ets:member(Tab, Id) orelse replay_hall_lib:get_replay_info(Id) =/= false of
                true ->
                    NewReplay = Replay#replay_role{list = [Id | List]},
                    combat_replay_mgr:acc_replay_reference(Id),
                    ets:update_counter(Tab, Id, {#replay_info.collect, 1}),
                    d_ets_lib:save_ets(replay_role, NewReplay),
                    {ok, Role};
                _ ->
                    {false, ?T("录像已失效")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 分享处理
-spec share(#role{}, Id::pos_integer(), Channel::pos_integer(), SrvId::bitstring(), CombatType::pos_integer()) -> {false, binary()} | {ok, #role{}}.
share(#role{guild_bag = #guild_bag{id = {0, _}}}, _Id, ?say_channel_guild, _, _) ->
    {false, ?T("当前没有公会")};
share(Role = #role{id = RoleId = {_, HallSrvId}}, ReplayId, Channel, ReplaySrvId, ?COMBAT_TYPE_SKY_LADDER) ->
    Id = {ReplayId, ReplaySrvId},
    case replay_hall_lib:get_replay_info(Id) of
        {ok, #replay_info{a_rid = ARid, b_rid = BRid, a_name = Name, b_name = TargetName, combat_type = CombatType, sec_type = SecType}} ->
            Tab = combat_replay_mgr:replay_info_tab(Id),
            SecTypeName = sec_type_name(CombatType, SecType),
            ets:update_counter(Tab, Id, {#replay_info.share, 1}),
            Msg = util:format_ex(?T("我分享了~s战斗录像~s，立即点击观看"),
                [color:format({blue, list_to_binary(["[", SecTypeName, "]"])}), color:format({combat_replay_hall, {HallSrvId, ReplaySrvId, Name, TargetName, ReplayId, CombatType}})]),
            say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg, check => <<Name/binary, TargetName/binary>>, alert => ?T("分享成功，可前往聊天界面查看")}),
            NRole = case RoleId =:= ARid orelse RoleId =:= BRid of
                        true -> role_trigger:fire(#evt_replay_share{}, Role);
                        _ -> Role
                    end,
            {ok, NRole};
        _ ->
            share(Role, ReplayId, Channel, ReplaySrvId, ?COMBAT_TYPE_TEST) %% 兼容跨服天梯老数据，只在本服存了replay_id作为Id的版本
    end;
share(Role = #role{id = RoleId = {_, HallSrvId}}, ReplayId, Channel, ReplaySrvId, ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION) ->
    Id = {ReplayId, ReplaySrvId},
    case replay_hall_lib:get_replay_info(Id) of
        {ok, #replay_info{a_rid = ARid, b_rid = BRid, a_name = Name, b_name = TargetName, combat_type = CombatType, sec_type = SecType}} ->
            Tab = combat_replay_mgr:replay_info_tab(Id),
            SecTypeName = sec_type_name(CombatType, SecType),
            ets:update_counter(Tab, Id, {#replay_info.share, 1}),
            Msg = util:format_ex(?T("我分享了~s战斗录像~s，立即点击观看"),
                [color:format({blue, list_to_binary(["[", SecTypeName, "]"])}), color:format({combat_replay_hall, {HallSrvId, ReplaySrvId, Name, TargetName, ReplayId, CombatType}})]),
            say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg, check => <<Name/binary, TargetName/binary>>, alert => ?T("分享成功，可前往聊天界面查看")}),
            NRole = case RoleId =:= ARid orelse RoleId =:= BRid of
                        true -> role_trigger:fire(#evt_replay_share{}, Role);
                        _ -> Role
                    end,
            {ok, NRole};
        _ ->
            {false, ?T("查找不到录像信息")}
    end;
share(Role = #role{id = RoleId = {_, SrvId}}, Id, Channel, _, _) ->
    case replay_hall_lib:get_replay_info(Id) of 
        {ok, #replay_info{a_rid = ARid, b_rid = BRid, a_name = Name, b_name = TargetName, combat_type = CombatType, sec_type = SecType}} ->
            Tab = combat_replay_mgr:replay_info_tab(Id),
            SecTypeName = sec_type_name(CombatType, SecType),
            ets:update_counter(Tab, Id, {#replay_info.share, 1}),
            Msg = util:format_ex(?T("我分享了~s战斗录像~s，立即点击观看"),
                        [color:format({blue, list_to_binary(["[", SecTypeName, "]"])}), color:format({combat_replay_hall, {SrvId, SrvId, Name, TargetName, Id, CombatType}})]),
            say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg, check => <<Name/binary, TargetName/binary>>, alert => ?T("分享成功，可前往聊天界面查看")}),
            NRole = case RoleId =:= ARid orelse RoleId =:= BRid of
                        true -> role_trigger:fire(#evt_replay_share{}, Role);
                        _ -> Role
                    end,
            {ok, NRole};
        _ ->
            {false, ?T("查找不到录像信息")}
    end.

%% @doc 统计播放次数
-spec inc_play(pos_integer()) -> ok.
inc_play(Id) ->
    Tab = combat_replay_mgr:replay_info_tab(Id),
    case ets:member(Tab, Id) of
        true ->
            LimitRound = video_data:get_const(hot_round_condition),
            case catch ets:lookup_element(Tab, Id, #replay_info.round) of
                Round when is_integer(Round) andalso Round >= LimitRound ->
                    ets:update_counter(Tab, Id, {#replay_info.play, 1}),
                    replay_hall_mgr:info({add_hot, Id});
                _ -> pass 
            end;
        _ -> pass 
    end,
    ok.

%% @doc 统计播放次数
-spec inc_play(pid(), pos_integer()) -> ok.
inc_play(RolePid, Id) ->
    Tab = combat_replay_mgr:replay_info_tab(Id),
    case ets:member(Tab, Id) of
        true ->
            LimitRound = video_data:get_const(hot_round_condition),
            role_trigger:async_fire(RolePid, #evt_replay_hall_watch{}),
            case catch ets:lookup_element(Tab, Id, #replay_info.round) of
                Round when is_integer(Round) andalso Round >= LimitRound ->
                    ets:update_counter(Tab, Id, {#replay_info.play, 1}),
                    replay_hall_mgr:info({add_hot, Id});
                _ -> pass
            end;
        _ -> pass
    end,
    ok.

%% @doc 查找伙伴信息数据
-spec get_partner(pos_integer(), pos_integer(), 1..2, SrvId::bitstring(), CombatType::pos_integer()) -> false | {ok, #replay_partner{}}.
get_partner(ReplayId, PartnerId, Type, SrvId, CombatType) when CombatType == ?COMBAT_TYPE_SKY_LADDER orelse CombatType == ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION ->
    Id = {ReplayId, SrvId},
    case replay_hall_lib:get_replay_info(Id) of
        {ok, #replay_info{a_plist = PList}} when Type =:= 1 ->
            case lists:keyfind(PartnerId, #replay_partner.id, PList) of
                P = #replay_partner{} ->
                    {ok, P};
                _ ->
                    false
            end;
        {ok, #replay_info{b_plist = PList}} ->
            case lists:keyfind(PartnerId, #replay_partner.id, PList) of
                P = #replay_partner{} ->
                    {ok, P};
                _ ->
                    false
            end;
        _ when CombatType == ?COMBAT_TYPE_SKY_LADDER ->
            get_partner(ReplayId, PartnerId, Type, SrvId, ?COMBAT_TYPE_TEST);  %% 兼容跨服天梯老数据
        _ -> false
    end;
get_partner(Id, PartnerId, Type, _, _) ->
    case replay_hall_lib:get_replay_info(Id) of 
        {ok, #replay_info{a_plist = PList}} when Type =:= 1 ->
            case lists:keyfind(PartnerId, #replay_partner.id, PList) of 
                P = #replay_partner{} ->
                    {ok, P};
                _ -> 
                    false 
            end;
        {ok, #replay_info{b_plist = PList}} ->
            case lists:keyfind(PartnerId, #replay_partner.id, PList) of 
                P = #replay_partner{} ->
                    {ok, P};
                _ -> 
                    false 
            end;
        _ -> 
            false 
    end.

%% @doc 查看聊天录像
-spec push_say_replay(pid(), list(), list(), pos_integer(), pos_integer(), pos_integer(), pos_integer()) -> ok.
push_say_replay(ConnPid, LikeL, Collects, ReplayId, SrvId, ?COMBAT_TYPE_SKY_LADDER, Channel) ->
    case replay_hall_lib:get_replay_info({ReplayId, SrvId}) of
        {ok, R = #replay_info{id = Id = {ReplayId, ReplaySid}, ext = ReplayExt, combat_type = CombatType, sec_type = SecType, a_plist = APlist, b_plist = BPlist}} ->  %% 兼容跨服情况
            APlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- APlist],
            BPlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- BPlist],
            CliExt = to_cli_ext(ReplayExt),
            NewR = R#replay_info{id = ReplayId, a_plist = APlist1, b_plist = BPlist1, ext = CliExt},
            Name = sec_type_name(CombatType, SecType),
            Flag = util:if_true(lists:member(Id, LikeL), ?true, ?false),
            IsCollect = util:if_true(lists:member(Id, Collects), ?true, ?false),
            {AFaceUpdateTime, AFaceFile} = list_util:keyfind(a_face, ReplayExt, {0, <<>>}),
            {BFaceUpdateTime, BFaceFile} = list_util:keyfind(b_face, ReplayExt, {0, <<>>}),
            Data = {Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, NewR},
            role:pack_send(ConnPid, 19908, {CombatType, Channel, Data}),
            ok;
         _ ->
             skip
    end;
push_say_replay(ConnPid, LikeL, Collects, ReplayId, SrvId, ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, Channel) ->
    case replay_hall_lib:get_replay_info({ReplayId, SrvId}) of
        {ok, R = #replay_info{id = Id = {ReplayId, ReplaySid}, ext = ReplayExt, combat_type = CombatType, sec_type = SecType, a_plist = APlist, b_plist = BPlist}} ->  %% 兼容跨服情况
            APlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- APlist],
            BPlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- BPlist],
            CliExt = to_cli_ext(ReplayExt),
            CliExt2 = case CombatType of
                          ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION -> [{?replay_info_ext_1, 0, ReplaySid, []} | CliExt];
                          _ -> CliExt
                      end,
            NewR = R#replay_info{id = ReplayId, a_plist = APlist1, b_plist = BPlist1, ext = CliExt2},
            Name = sec_type_name(CombatType, SecType),
            Flag = util:if_true(lists:member(Id, LikeL), ?true, ?false),
            IsCollect = util:if_true(lists:member(Id, Collects), ?true, ?false),
            {AFaceUpdateTime, AFaceFile} = list_util:keyfind(a_face, ReplayExt, {0, <<>>}),
            {BFaceUpdateTime, BFaceFile} = list_util:keyfind(b_face, ReplayExt, {0, <<>>}),
            Data = {Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, NewR},
            role:pack_send(ConnPid, 19908, {CombatType, Channel, Data}),
            ok;
         _ ->
             skip
    end;
push_say_replay(ConnPid, LikeL, Collects, ReplayId, _SrvId, _, Channel) ->
    case replay_hall_lib:get_replay_info(ReplayId) of
        {ok, R = #replay_info{combat_type = CombatType, ext = ReplayExt, sec_type = SecType, a_plist = APlist, b_plist = BPlist}} ->
            APlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- APlist],
            BPlist1 = [P#replay_partner{eqms = [], artifacts = [], skills = [], ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)},
                {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0)}]}
                || P = #replay_partner{ext = Ext} <- BPlist],
            CliExt = to_cli_ext(ReplayExt),
            NewR = R#replay_info{a_plist = APlist1, b_plist = BPlist1, ext = CliExt},
            Name = sec_type_name(CombatType, SecType),
            Flag = util:if_true(lists:member(ReplayId, LikeL), ?true, ?false),
            IsCollect = util:if_true(lists:member(ReplayId, Collects), ?true, ?false),
            {AFaceUpdateTime, AFaceFile} = list_util:keyfind(a_face, ReplayExt, {0, <<>>}),
            {BFaceUpdateTime, BFaceFile} = list_util:keyfind(b_face, ReplayExt, {0, <<>>}),
            Data = {Name, Flag, IsCollect, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, NewR},
            role:pack_send(ConnPid, 19908, {CombatType, Channel, Data}),
            ok;
        _ ->
            skip
    end.
