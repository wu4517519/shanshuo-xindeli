%%----------------------------------------------------
% 排行榜RPC
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rank_rpc).
-export([handle/3]).
-include("common.hrl").
-include("role.hrl").
-include("rank.hrl").

%% 获取排行榜数据
handle(12900, {RType0, Start0, Num0, IsCluster}, Role) ->
    case rank:check_rank_cond(Role) of
        ok ->
            NewRType0 = case IsCluster =:= ?true of
                            true -> rank_zone:local_type_group_type(RType0);
                            _ -> RType0
                        end,
            NewRType = util:if_true(NewRType0 =:= 0, RType0, NewRType0),  %% 还原跨服临时榜
            {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
            case rank_pack:pack(Role, NewRType, Start0, Num0) of
                {_, Start, Num, Len, CTime, MyRank, Lev, FaceId, AvatarId, Name, MyVal1, MyVal2, MyVal3, PageList} when IsCluster =:= ?true->
                    {reply, {IsCluster, RType0, Start, Num, Len, CTime, MyRank, Lev, FaceId, AvatarId, Name, MyVal1, MyVal2, MyVal3, PageList, FaceUpdateTime, FaceFile}};
                {RType, Start, Num, Len, CTime, MyRank, Lev, FaceId, AvatarId, Name, MyVal1, MyVal2, MyVal3, PageList} ->
                    {reply, {IsCluster, RType, Start, Num, Len, CTime, MyRank, Lev, FaceId, AvatarId, Name, MyVal1, MyVal2, MyVal3, PageList, FaceUpdateTime, FaceFile}};
                error ->
                    ok
            end;
        _ ->
            ok
    end;

%% 获取排行榜最后更新时间
handle(12901, {RType, IsCluster}, Role) ->
    case rank:check_rank_cond(Role) of
        ok ->
            NewRType0 = case IsCluster =:= ?true of
                            true -> rank_zone:local_type_group_type(RType);
                            _ -> RType
                        end,
            NewRType = util:if_true(NewRType0 =:= 0, RType, NewRType0),  %% 还原跨服临时榜
            {reply, {IsCluster, RType, rank_pack:get_last_update_time(NewRType)}};
        _ ->
            ok
    end;

%% 获取排行榜界面显示数据
handle(12902, {IsCluster}, Role) ->
    case rank:check_rank_cond(Role) of
        ok ->
            {reply, {IsCluster, rank_pack:show(IsCluster)}};
        _ ->
            ok
    end;

%% 获取帮会排行榜数据
handle(12903, {Start, Num, IsCluster}, Role) ->
    case rank:check_rank_cond(Role) of
        ok ->
            NewRType = case IsCluster =:= ?true of
                           true -> rank_zone:local_type_group_type(?rank_guild);
                           _ -> ?rank_guild
                       end,
            case rank_pack:pack(Role, NewRType, Start, Num) of
                error -> ?ERR("~ts:get_guild_rank_error", [Role#role.name]), ok;
                Data -> {reply, Data}
            end;
        _ ->
            ok
    end;

%% 获取英雄排行榜数据
handle(12904, {Start, Num}, Role) ->
    {reply, rank_pack:pack(Role, ?rank_days_partner, Start, Num)};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
