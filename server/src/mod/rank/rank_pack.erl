%%----------------------------------------------------
% 排行榜数据打包
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rank_pack).
-export([
    get_last_update_time/1
    ,pack/4
    ,show/1
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("rank.hrl").
-include("guild.hrl").
-include("arena.hrl").
-include("unit.hrl").
-include("item.hrl").
-include("var.hrl").
-include("avatar.hrl").
-include("endless.hrl").
-include("sky_ladder.hrl").
-include("dungeon_heaven.hrl").

%% @doc 获取指定类型排行榜最后更新时间
-spec get_last_update_time(RType::non_neg_integer()) -> non_neg_integer().
get_last_update_time(?rank_guild) -> guild_rank:get_rank_list_last_time();
get_last_update_time(?rank_arena) -> arena_mgr:get_rank_list_last_time();
get_last_update_time(?rank_days_dungeon) ->    get_last_update_time(?rank_dungeon);
get_last_update_time(?rank_days_star_tower) -> get_last_update_time(?rank_star_tower);
get_last_update_time(?rank_days_arena) ->      get_last_update_time(?rank_arena);
get_last_update_time(?rank_days_role_power) -> get_last_update_time(?rank_role_power);
get_last_update_time(?rank_days_endless_round) ->  get_last_update_time(?rank_endless_round);
get_last_update_time(?rank_days_gemstone_power) ->  get_last_update_time(?rank_gemstone);
get_last_update_time(?rank_days_cross_role_power) ->  get_last_update_time(?rank_cross_role_power);
%% get_last_update_time(?rank_days_cross_hallows) ->  get_last_update_time(?rank_cross_hallows);
get_last_update_time(RType) ->
    try
        ets:lookup_element(sys_rank, RType, #rank.ctime)
    catch
        _:_ -> 0
    end.

%% @doc 计算排行榜变化时间，若排行榜时间改变，更新排行榜；若排行榜时间未改变，比较上次请求时间，若请求时间超过指定时间，则更新排行榜；
calc_last_update_time(Type, Time, TimeoutSec) ->
    Now = date:unixtime(),
    {OldTime, LastRpcTime} = get_rpc_last_update_time(Type, {Time, Now}),
    case Time =:= OldTime of
        false ->                                % 排行榜发生变化
            set_rpc_last_update_time(Type, {Time, Now}),
            Time;
        true ->                                 % 排行榜未变化
            RpcTime = LastRpcTime + TimeoutSec, % 判断上次请求时间，计算是否超时，若超时，更新排行榜，否则不更新
            case Now > RpcTime of
                true ->                         % 更新排行榜，Time + 1为了使客户端进行比较发生变化
                    set_rpc_last_update_time(Type, {Time, Now}),
                    Time + 1;
                false ->                        % 不更新排行榜
                    Time
            end
    end.

%% @doc 上次获取指定类型排行榜变更时间的时间戳
set_rpc_last_update_time(Type, Val) ->
    put({rank_rpc_last_update_time, Type}, Val).

%% @doc 获取上次请求指定类型排行榜变更时间的时间戳
get_rpc_last_update_time(Type, DefVal) ->
    case get({rank_rpc_last_update_time, Type}) of
        undefined ->
            set_rpc_last_update_time(Type, DefVal),
            DefVal;
        Val -> Val
    end.

%% @doc 分页获取指定榜数据 第Page页数据
-spec pack(#role{}, RType::pos_integer(), Start::pos_integer(), Num::pos_integer()) -> Result::tuple().
pack(Role, RType, Page, Num) when Num < 1 orelse Num > 1000 ->
    pack(Role, RType, Page, 100);

%% 帮会排行榜
pack(#role{guild_bag = #guild_bag{id = Gid, name = Gname}}, ?rank_guild, Start0, Num) ->
    case guild_rank:call(get_rank_list) of
        {ok, CTime, L} ->
            Len = length(L),
            Start = util:check_range(Start0, 1, max(1,Len)),
            PageList = lists:sublist(L, Start, Num),
            {MyRank, Lev, Power, LeaderName} =
                case lists:keyfind(Gid, #guild_rank.id, L) of
                    #guild_rank{index = Idx, lev = Lev1, power = Power1, leader_name = LeaderName1} -> {Idx, Lev1, Power1, LeaderName1};
                    _ -> {0, 0, 0, <<>>}
                end,
            {Start, Num, Len, CTime, MyRank, Gname, LeaderName, Lev, Power, PageList};
        _ ->
            error
    end;

pack(#role{guild_bag = #guild_bag{id = Gid, name = Gname}}, RType = ?rank_cross_guild, Start0, Num) ->
    #rank{list = L, ctime = CTime} = rank_mgr:lookup(RType),
    Len = length(L),
    Start = util:check_range(Start0, 1, max(1,Len)),
    List = [to_cli(RType, RankRc) || RankRc <- L],
    PageList = lists:sublist(List, Start, Num),
    {MyRank, Lev, Power, LeaderName} =
        case lists:keyfind(Gid, #guild_rank.id, List) of
            #guild_rank{index = Idx, lev = Lev1, power = Power1, leader_name = LeaderName1} -> {Idx, Lev1, Power1, LeaderName1};
            _ -> {0, 0, 0, <<>>}
        end,
    {Start, Num, Len, CTime, MyRank, Gname, LeaderName, Lev, Power, PageList};

%% 天梯排行榜
pack(#role{id = RoleId, power = Power, lev = Lev, face_id = FaceId, name = Name, m_avatar = #m_avatar{used = AvatarId}}, RType = ?rank_cross_sky_ladder, Start0, Num) ->
    RankL = sky_ladder:list_rank(Num),
    List = [to_cli(RType, SkyLadderRole) || SkyLadderRole <- RankL],
    Len = length(List),
    MyRank = sky_ladder:role_rank(RoleId),
    {RType, Start0, Num, Len, 0, MyRank, Lev, FaceId, AvatarId, Name, Power, 0, 0, List};

%% 七天排行副本
pack(Role, RType = ?rank_days_dungeon, Start0, Num) ->
    case days_rank_mgr:check_open_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    do_pack(Role, RType, Start0, Num, Rank);
                Err ->
                    ?ERR("[~ts]无法找到七天排行榜:~w", [Role#role.name, Err]),
                    error
            end;
        _ ->
            pack(Role, ?rank_dungeon, Start0, Num)
    end;
%% 七天排行星命塔
pack(Role, RType = ?rank_days_star_tower, Start0, Num) ->
    case days_rank_mgr:check_open_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    do_pack(Role, RType, Start0, Num, Rank);
                Err ->
                    ?ERR("[~ts]无法找到七天排行榜:~w", [Role#role.name, Err]),
                    error
            end;
        _ ->
            pack(Role, ?rank_star_tower, Start0, Num)
    end;
%% 七天排行竞技场
pack(Role, RType = ?rank_days_arena, Start0, Num) ->
    case days_rank_mgr:check_open_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    do_pack(Role, RType, Start0, Num, Rank);
                Err ->
                    ?ERR("[~ts]无法找到七天排行榜:~w", [Role#role.name, Err]),
                    error
            end;
        _ ->
            Rank = days_rank_mgr:arena_to_rank(),
            do_pack(Role, RType, Start0, Num, Rank)
    end;
%% 七天排行角色战力
pack(Role, RType = ?rank_days_role_power, Start0, Num) ->
    case days_rank_mgr:check_open_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    do_pack(Role, RType, Start0, Num, Rank);
                Err ->
                    ?ERR("[~ts]无法找到七天排行榜:~w", [Role#role.name, Err]),
                    error
            end;
        _ ->
            pack(Role, ?rank_role_power, Start0, Num)
    end;
%% 七天英雄排行榜
pack(Role = #role{id = Rid, lev = Lev, face_id = FaceId, name = Name, m_avatar = #m_avatar{used = AvatarId}}, RType = ?rank_days_partner, Start0, Num) ->
    #rank{list = L, len = Len, ctime = CTime} =
    case days_rank_mgr:check_open_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    Rank;
                Err ->
                    ?ERR("[~ts]无法找到七天排行榜:~w", [Role#role.name, Err]),
                    #rank{}
            end;
        _ ->
            rank_mgr:lookup(RType)
    end,
    Start = util:check_range(Start0, 1, max(1,Len)),
    PageList = lists:sublist(L, Start, Num),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {MyRank, Pid, PBid, PLev, PQuality, PStar, PPower} =
        case lists:keyfind(Rid, #rank_rc.id, L) of
            #rank_rc{idx = Idx, val1 = PPower1, ext = #partner{id = Pid1, bid = PBid1, lev = PLev1}, val2 = PQuality1, val3 = PStar1} ->
                {Idx, Pid1, PBid1, PLev1, PQuality1, PStar1, PPower1};
            _ ->
                [#partner{id = Pid1, bid = PBid1, lev = PLev1, quality = PQuality1, star = PStar1, power = PPower1} | _] = rank:get_partners_in_rank(Role, 0),
                {0, Pid1, PBid1, PLev1, PQuality1, PStar1 ,PPower1}
        end,
    PageList1 = [to_cli(RType, I) || I <- PageList],
    {Start, Num, Len, CTime, MyRank, Lev, FaceId, AvatarId, Name, Pid, PBid, PLev, PQuality, PStar, PPower, FaceUpdateTime, FaceFile, PageList1};
%% 七天排行无尽试炼
pack(Role, RType = ?rank_days_endless_round, Start0, Num) ->
    case days_rank_mgr:check_open_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    do_pack(Role, RType, Start0, Num, Rank);
                Err ->
                    ?ERR("[~ts]无法找到七天排行榜:~w", [Role#role.name, Err]),
                    error
            end;
        _ ->
            pack(Role, ?rank_endless_round, Start0, Num)
    end;
%% 七天排行宝石等级
pack(Role, RType = ?rank_days_gemstone_power, Start0, Num) ->
    case days_rank_mgr:check_open_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    do_pack(Role, RType, Start0, Num, Rank);
                Err ->
                    ?ERR("[~ts]无法找到七天排行榜:~w", [Role#role.name, Err]),
                    error
            end;
        _ ->
            pack(Role, ?rank_gemstone_power, Start0, Num)
    end;
%% 七天临时排行榜
pack(Role = #role{}, RType, Start0, Num) when RType =:= ?rank_days_adventure orelse
    RType =:= ?rank_loss_gold orelse RType =:= ?rank_days_treasure ->
    case days_rank_mgr:check_open_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    do_pack(Role, RType, Start0, Num, Rank);
                Err ->
                    ?ERR("[~ts]无法找到七天排行榜:~w", [Role#role.name, Err]),
                    error
            end;
        _ ->
            Rank = rank_mgr:lookup(RType),
            do_pack(Role, RType, Start0, Num, Rank)
    end;
%% 七天跨服排行战力
pack(Role, RType = ?rank_days_cross_role_power, Start0, Num) ->
    case days_rank_mgr:check_open_cluster_type([RType]) of
        [] ->
            case days_rank_mgr:get_rank_bak(by_type, RType) of
                {ok, #{rank := Rank}} ->
                    do_pack(Role, RType, Start0, Num, Rank);
                Err ->
                    ?ERR("[~ts]无法找到七天跨服排行榜:~w", [Role#role.name, Err]),
                    error
            end;
        _ ->
            pack(Role, ?rank_cross_role_power, Start0, Num)
    end;
%% %% 七天跨服排行圣器
%% pack(Role, RType = ?rank_days_cross_hallows, Start0, Num) ->
%%     case days_rank_mgr:check_open_cluster_type([RType]) of
%%         [] ->
%%             case days_rank_mgr:get_rank_bak(by_type, RType) of
%%                 {ok, #{rank := Rank}} ->
%%                     do_pack(Role, RType, Start0, Num, Rank);
%%                 Err ->
%%                     ?ERR("[~ts]无法找到七天跨服排行榜:~w", [Role#role.name, Err]),
%%                     error
%%             end;
%%         _ ->
%%             pack(Role, ?rank_cross_hallows, Start0, Num)
%%     end;
%% %% 七天跨服排行临时榜
%% pack(Role, RType, Start0, Num) when RType =:= ?rank_cross_endless orelse RType =:= ?rank_days_cross_gemstone
%%     orelse RType =:= ?rank_days_cross_recruit orelse RType =:= ?rank_days_cross_loss_gold orelse RType =:= ?rank_days_cross_divination->
%%     case days_rank_mgr:check_open_cluster_type([RType]) of
%%         [] ->
%%             case days_rank_mgr:get_rank_bak(by_type, RType) of
%%                 {ok, #{rank := Rank}} ->
%%                     do_pack(Role, RType, Start0, Num, Rank);
%%                 Err ->
%%                     ?ERR("[~ts]无法找到七天跨服排行榜:~w", [Role#role.name, Err]),
%%                     error
%%             end;
%%         _ ->
%%             Rank = rank_mgr:lookup(RType),
%%             do_pack(Role, RType, Start0, Num, Rank)
%%     end;
%% 通用榜
pack(Role, RType, Start0, Num) ->
    Rank = rank_mgr:lookup(RType),
    do_pack(Role, RType, Start0, Num, Rank).

do_pack(Role = #role{id = Rid, lev = Lev, face_id = FaceId, name = Name, m_avatar = #m_avatar{used = AvatarId}}, RType, Start0, Num, #rank{list = L, len = Len, ctime = CTime}) ->
    Start = util:check_range(Start0, 1, max(1,Len)),
    PageList = lists:sublist(L, Start, Num),
    {MyRank, MyVal1, MyVal2, MyVal3} = def_val(rank:my_rank(Rid, L), RType, Role),
    {RType, Start, Num, Len, CTime, MyRank, Lev, FaceId, AvatarId, Name, MyVal1, MyVal2, MyVal3, PageList}.

to_cli(?rank_days_partner, #rank_rc{rid = Rid, srv_id = SrvId, name = Name, lev = Lev, face_id = FaceId, avatar_bid = AvatarId, idx = Idx, val1 = PPower, ext = #partner{id = Pid, bid = PBid, lev = PLev}, val2 = PQuality, val3 = PStar, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile}) ->
    {Rid, SrvId, Name, Lev, FaceId, AvatarId, PPower, Idx, Pid, PBid, PLev, PQuality, PStar, LookId, FaceUpdateTime, FaceFile};
to_cli(?rank_cross_sky_ladder, #sky_ladder_role{id = {Rid, SrvId},  name = Name, gname = GName, face = FaceId, rank = Rank, lev = Lev, avatar_id = AvatarId, power = Power, lookid = LookId}) ->
    #rank_rc{rid = Rid, srv_id = SrvId, name = Name, guild_name = GName, lev = Lev, face_id = FaceId, avatar_bid = AvatarId, val1 = Power, idx = Rank, look_id = LookId};
to_cli(?rank_cross_guild, #rank_rc{idx = Idx, id = Gid, guild_name = Gname, lev = Lev, power = Power, val1 = Power, val2 = MembersNum, val3 = MembersMax, time = CreateTime, face_id = Face, avatar_bid = AvatarId, all_power = Power, is_cross = true, rid = LeaderRId, srv_id = LeaderSrvId, name = LeaderName, look_id = LookId, ext = [#{rlev := RLev}]}) ->
    #guild_rank{index = Idx, id = Gid, name = Gname, lev = Lev, leader_name = LeaderName, leader_id = {LeaderRId, LeaderSrvId}, members_max = MembersMax, members_num = MembersNum, create_time = CreateTime, power = Power, leader_face = Face, leader_lev = RLev, leader_avatar_bid = AvatarId, leader_look_id = LookId};
to_cli(_RType, Rc) -> Rc.

%% @doc 排行榜默认值
def_val({0, 0, 0, 0}, ?rank_role_power, #role{power = Power, lev = Lev}) -> {0, Power, Lev, 0};
def_val({0, 0, 0, 0}, ?rank_cross_role_power, #role{power = Power, lev = Lev}) -> {0, Power, Lev, 0};
def_val({0, 0, 0, 0}, ?rank_endless_round, #role{m_endless = #m_endless{max_id = MaxId}}) -> {0, MaxId, 0, 0};
def_val({0, 0, 0, 0}, ?rank_dungeon_heaven, #role{m_dun_heaven = #m_dungeon_heaven{chapter_list = L}}) ->
    Star = lists:sum([Star || #heaven_chapter{star = Star} <- L]),
    {0, Star, 0, 0};
def_val(Data, _RType, _R) -> Data.

%% @doc 排行榜界面显示(是否跨服)
-spec show(pos_integer()) -> list().
show(1) ->
    Temp = days_rank_mgr:check_open_cluster_type(?rank_cluster_temp_types),
    show(?rank_cross_types ++ Temp, []);
show(_) ->
    Temp = days_rank_mgr:check_open_type(?rank_temp_types),
    show(?rank_show_types ++ Temp, []).
show([], Acc) ->
    Acc;
show([Type|Rest], Acc) ->
    case show_type(Type) of
        Data = {_, _} ->
            show(Rest, [Data|Acc]);
        _ ->
            show(Rest, Acc)
    end.

show_type(RType = ?rank_arena) ->
    case arena_lib:rank_role(1) of
        {ok, #arena_role{id = {Rid, SrvId}, name = Name, gname = GName, score = Score, face = FaceId, avatar_id = AvatarId, face_update_time = FaceUpdateTime, face_file = FaceFile}} ->
            {RType, {Name, Rid, SrvId, GName, FaceId, AvatarId, Score, 0, 0, FaceUpdateTime, FaceFile}};
        false ->
            {RType, {<<>>, 0, <<>>, <<>>, 0, 0, 0, 0, 0, 0, <<>>}}
    end;
show_type(RType = ?rank_guild) ->
    case guild_rank:call(get_rank_list) of
        {ok, _CTime, L} ->
            case lists:keyfind(1, #guild_rank.index, L) of
                #guild_rank{id = {Gid, SrvId}, name = GName, power = Val1, lev = Val2, exp = Val3, leader_name = LName, leader_face = FaceId, leader_avatar_bid = AvatarId, leader_face_update_time = FaceUpdateTime, leader_face_file = FaceFile} ->
                    {RType, {LName, Gid, SrvId, GName, FaceId, AvatarId, Val1, Val2, Val3, FaceUpdateTime, FaceFile}};
                _ ->
                    {RType, {<<>>, 0, <<>>, <<>>, 0, 0, 0, 0, 0, 0, <<>>}}
            end;
        _ ->
            {RType, {<<>>, 0, <<>>, <<>>, 0, 0, 0, 0, 0, 0, <<>>}}
    end;
show_type(RType = ?rank_cross_sky_ladder) ->
    RType0 = rank_zone:group_type_local_type(RType),
    case sky_ladder:list_rank(1) of
        [#sky_ladder_role{name = Name, id = {Rid, SrvId}, gname = GName, face = FaceId, avatar_id = AvatarId, power = Val1, face_update_time = FaceUpdateTime, face_file = FaceFile} | _] ->
            {RType0, {Name, Rid, SrvId, GName, FaceId, AvatarId, Val1, 0, 0, FaceUpdateTime, FaceFile}};
        _ ->
            {RType0, {<<>>, 0, <<>>, <<>>, 0, 0, 0, 0, 0, 0, <<>>}}
    end;
show_type(RType) when RType > 1000->
    #rank{list = RankList} =  rank_mgr:lookup(RType),
    RType0 = rank_zone:group_type_local_type(RType),
    case lists:keyfind(1, #rank_rc.idx, RankList) of
        #rank_rc{rid = Rid, srv_id = SrvId, name = Name, face_id = FaceId, guild_name = GName, val1 = Val1, val2 = Val2, val3 = Val3, avatar_bid = AvatarId, face_update_time = FaceUpdateTime, face_file = FaceFile} ->
            {RType0, {Name, Rid, SrvId, GName, FaceId, AvatarId, Val1, Val2, Val3, FaceUpdateTime, FaceFile}};
        _ ->
            {RType0, {<<>>, 0, <<>>, <<>>, 0, 0, 0, 0, 0, 0, <<>>}}
    end;
show_type(RType = ?rank_days_gemstone_power) ->
    #rank{list = RankList} =  rank_mgr:lookup(?rank_gemstone_power),
    case lists:keyfind(1, #rank_rc.idx, RankList) of
        #rank_rc{rid = Rid, srv_id = SrvId, name = Name, face_id = FaceId, guild_name = GName, val1 = Val1, val2 = Val2, val3 = Val3, avatar_bid = AvatarId, face_update_time = FaceUpdateTime, face_file = FaceFile} ->
            {RType, {Name, Rid, SrvId, GName, FaceId, AvatarId, Val1, Val2, Val3, FaceUpdateTime, FaceFile}};
        _ ->
            {RType, {<<>>, 0, <<>>, <<>>, 0, 0, 0, 0, 0, 0, <<>>}}
    end;
show_type(RType) ->
    #rank{list = RankList} =  rank_mgr:lookup(RType),
    case lists:keyfind(1, #rank_rc.idx, RankList) of
        #rank_rc{rid = Rid, srv_id = SrvId, name = Name, face_id = FaceId, guild_name = GName, val1 = Val1, val2 = Val2, val3 = Val3, avatar_bid = AvatarId, face_update_time = FaceUpdateTime, face_file = FaceFile} ->
            {RType, {Name, Rid, SrvId, GName, FaceId, AvatarId, Val1, Val2, Val3, FaceUpdateTime, FaceFile}};
        _ ->
            {RType, {<<>>, 0, <<>>, <<>>, 0, 0, 0, 0, 0, 0, <<>>}}
    end.
