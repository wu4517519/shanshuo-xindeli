%%%-------------------------------------------------------------------
%%% @author Zhao
%%% @copyright (C) 2014, <COMPANY>
%%% @doc
%%%     角色扩展杂项功能
%%% @end
%%% Created : 03. 九月 2014 19:32
%%%-------------------------------------------------------------------
-module(role_misc).
-author("Zhao").

%% API
-export([
     set_game_set/2
    ,get_game_set/1
    ,name/1
    ,rand_name/1
    ,check_name/1
    ,rename/3
    ,insert_name/2
    ,check_cd/1
    ,check_cd/2
    ,check_cd_with_end_time/1
    ,check_cd_with_end_time/2
    ,calc_power/1
    ,worship/3
    ,push_worship/1
    ,push_cluster_worship/1
    ,push_peak_worship/1
    ,worship_status/2
    ,worship_status/3
    ,check_open_cond/2
    ,get_city_name/1

    ,get_backdrop/1
    ,def_backdrop/0
    ,set_backdrop/2
]).

%% Inline functions
-compile({inline, [get_cd/1]}).

-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("login.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("log.hrl").
-include("attr.hrl").
-include("arena.hrl").
-include("combat.hrl").
-include("role_online.hrl").
-include("trigger.hrl").
-include("formation.hrl").
-include("var.hrl").
-include("sky_ladder.hrl").
-include("dungeon.hrl").
-include("arena_cluster.hrl").
-include("role_room.hrl").
-include("home.hrl").
-include("home_pet.hrl").
-include("recruit.hrl").
-include("guild_skill.hrl").

-define(CHECK_ROLE_SINEW_LOOP_MS, ?minu_ms(5)).
-define(BUG_SINEW_TIMES, 10).
-define(ADD_SINEW_VALUE, 60).

-define(rename_cd, 20).%% 秒

%% @spec set_game_set(Role) -> {ok， NewRole, Code}
%% Code = int() 客户端传过来的 2进制转10进制数
%% @doc 系统设置
set_game_set(Role = #role{}, Code)->
    {ok, Role#role{game_set = Code}, Code}.

%% @spec get_game_set(Role) -> int()
%% @doc 获取系统设置
get_game_set(#role{game_set = GameSet})->
    util:if_undefined(GameSet, 0).

%% 名字修正
-spec name(bitstring()) -> bitstring().
name(<<"【R"/utf8, _/binary>>) -> ?T("召唤师");
name(Name) -> Name.

%% @doc 随机生成一个名字
-spec rand_name(Rid::integer()) -> bitstring().
rand_name(Rid) ->
    do_rand_name(0, Rid).
do_rand_name(3, Rid) ->
    util:fbin(<<"【R~w"/utf8>>, [Rid]);
do_rand_name(N, Rid) ->
    Name1 = util:rand_list(random_name_data:list(1)),
    Name2 = util:rand_list(random_name_data:list(2)),
    Name3 = util:rand_list(random_name_data:list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    case check_name_used(Name) of
        {ok, NewName} -> NewName;
        _ -> do_rand_name(N + 1, Rid)
    end.

%% @spec check_name(Name) ->{error, Msg}|{ok, NewName}
%% @doc 检查名字是否合法
%%check_name(Name) -> {ok, Name}.
check_name(<<"【"/utf8, _Bin/binary>>) ->
    {error, ?T("名字不合法")};
check_name(Name) ->
    Name1 = ?l2b([string_util:trim(?b2l(Name))]),
    NLen = string_util:name_width(Name1),
    %% NLen = string_util:utf8_len(Name1),
    if
        NLen < ?role_name_min_len orelse NLen > ?role_name_max_len ->
            {error, ?T("名字长度为2~6个汉字")};
        true ->
            case keyword:check(name, Name1) of
                false -> {error, ?T("名字不合法")};
                true -> check_name_used(Name1)
            end
    end.
%% 检查名字是否正在被使用
check_name_used(Name) ->
    case db:get_one("SELECT COUNT(*) FROM role WHERE name = ?", [Name]) of
        {error, _} -> {error, ?T("检查名字存在失败1")};
        {ok, Num} when Num > 0 -> {error, ?T("角色名已存在")};
        {ok, _} ->
            case db:get_one("SELECT COUNT(*) FROM mod_old_name WHERE name = ?", [Name]) of
                {error, _} -> {error, ?T("检查名字存在失败2")};
                {ok, Num} when Num > 0 -> {error, ?T("角色名已存在")};
                {ok, _} ->
                    {ok, Name}
            end
    end.

%% @doc 设置名字，会判断一些字符长度是否合法等处理。
-spec rename(#role{}, bitstring(), Sex::non_neg_integer()) -> {error, bitstring()} |{ok, #role{}}.
rename(#role{name = Name, sex = Sex}, Name, Sex) ->
    {error, ?T("角色信息没有变化")};
rename(_Role,  <<"【"/utf8, _Bin/binary>>, _Sex) ->
    {error, ?T("名字不合法")};
rename(Role = #role{name = Name}, Name, Sex) -> %% 名称不变
    do_rename(Role, Name, Sex);
rename(Role, Name, Sex) ->
    case check_name(Name) of
        {error, Reason} -> {error, Reason};
        {ok, Name1}->
            do_rename(Role, Name1, Sex)
    end.
do_rename(Role = #role{s_name = SName}, Name, Sex) when SName < 2 -> %% 首次起名 改性别
    case insert_name(Name, Role, Sex) of
        {error, Msg} ->
            {error, Msg};
        {ok, NRole} ->
            NRole1 = NRole#role{face_id = role_face:def_face(NRole)},
            NRole2 = role_looks:init(NRole1),
            NRole3 = partner:init_role_partner(NRole2),
            NRole4 = formation_lib:get_info(NRole3#role{m_formation = formation_lib:init(NRole3)}),
            role_lib:push_base_info(NRole4),
            {ok, NRole4}
    end;
do_rename(Role = #role{s_name = 2, sex = Sex}, Name, _Sex) -> %% 再赠一次免费改名
    case sys_env:get(sys_ban_rename, false) of
        true ->
            {error, ?T("功能维护中，暂时关闭，请谅解")};
        _ ->
            case insert_name(Name, Role, Sex) of
                {error, Msg} ->
                    {error, Msg};
                {ok, NRole} ->
                    notice:alert(?T("改名成功")),
                    {ok, NRole}
            end
    end;
do_rename(Role = #role{name = <<"【"/utf8, _Bin/binary>>, sex = Sex}, Name, _Sex) ->
    case sys_env:get(sys_ban_rename, false) of
        true ->
            {error, ?T("功能维护中，暂时关闭，请谅解")};
        _ ->
            case insert_name(Name, Role, Sex) of
                {error, Msg} ->
                    {error, Msg};
                {ok, NRole} ->
                    notice:alert(?T("改名成功")),
                    {ok, NRole}
            end
    end;
do_rename(Role = #role{sex = Sex}, Name, _Sex) ->
    case sys_env:get(sys_ban_rename, false) of
        true ->
            {error, ?T("功能维护中，暂时关闭，请谅解")};
        _ ->
            case role_gain:do(Role, [#loss{label = gold, val = 200}]) of
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {ok, Role1} ->
                    case insert_name(Name, Role1, Sex) of
                        {error, Msg} ->
                            {error, Msg};
                        {ok, NRole} ->
                            notice:alert(?T("改名成功")),
                            {ok, NRole}
                    end
            end
    end.

%% @spec get_backdrop(Role) -> lists()
%% @doc 获取全部可设置空间背景
get_backdrop(#role{backdrop_list = FaceList, m_home_pet = #m_home_pet{photos_had = Photos}}) ->
    [def_backdrop() | FaceList] ++ [IdT|| IdT <- Photos].

def_backdrop() -> 0.

%% @spec set_backdrop(Role, FaceId) -> {ok, NewRole}|{error, Msg}
%% FaceId = int() 客户端传来所要设置的头像
%% @doc 设置头像功能 需要判断是否在已有或基础头像内
set_backdrop(Role = #role{backdrop_id = BackdropId}, BackdropId) ->
    {ok, Role};
set_backdrop(Role, BackdropId) ->
    case lists:member(BackdropId, get_backdrop(Role)) of
        true ->
            NRole = Role#role{backdrop_id = BackdropId},
            role_robot:sync_role(NRole),
            {ok, NRole};
        false ->
            {error, ?T("空间背景设置失败")}
    end.

%% 向数据库插入数据，以及更新一些数据
insert_name(Name, Role = #role{sex = Sex}) ->
    insert_name(Name, Role, Sex).
insert_name(Name, Role = #role{account = Account, name = OldName, id = {Rid, SrvId}, s_name = SName, login = Login}, Sex) ->
    Now = date:unixtime(),
    Sql = "update `role` set `name` = ?, sex=?, login_time=? where rid=? and srv_id=?;",
    case db:execute(Sql, [Name, Sex, Now, Rid, SrvId]) of
        {error, _} -> {error, ?T("该名称已被使用")};
        {ok, 0} -> {error, ?T("更改失败")};
        {ok, _} ->
            NRole = role_trigger:fire(#evt_name{}, Role#role{name = Name, sex = Sex, s_name = max(1, SName) + 1, login = Login#login{log_login_time = Now}}),
            case OldName of
                <<"【"/utf8, _/binary>> -> skip;
                Name -> skip;
                _ ->
                    db:insert("insert into mod_old_name (name,rid,srv_id,ctime) values(?,?,?,?)", [OldName, Rid, SrvId, Now])
            end,
            big_world_lib:cast(center_all, d_ets_lib, save_d_ets, [invite_code_acc, {Account, 1}]),
            friend:save_info(NRole),
            invite_code:sync_info(NRole),
            guild_member:update(NRole, sync),
            arena_mgr:sync_role(NRole, all),
            role_match:update(NRole),
            ets:delete(role_name_index, OldName),
            role_query:sync_cache(NRole),
            role_query:sync_index(NRole),
            log:save(login, {NRole}),
            arena_champion_mgr:sync_role(NRole, all),
            endless_employ:sync(NRole),
            sky_ladder_mgr:sync_role(NRole, all),
            primus:sync_role(NRole),
            role_robot:sync_role(NRole),
            role_data:sync_reg(NRole),
            rank_listener:update_val(name, {Rid, SrvId}, Name),
            {ok, NRole}
    end.

%% @doc 推送个人被膜拜数据
-spec push_worship(#role{}) -> ok.
push_worship(#role{id = RoleId}) ->
    Worship = var:get_role_var(RoleId, other, ?var_role_var_worship, 0),
    sys_conn:pack_send(10317, {Worship}),
    ok.

%% @doc 推送个人被膜拜数据
-spec push_cluster_worship(#role{}) -> ok.
push_cluster_worship(#role{id = RoleId}) ->
    Worship = var:get_role_var(RoleId, other, ?var_role_var_cluster_champion_worship, 0),
    sys_conn:pack_send(10319, {Worship}),
    ok.

%% @doc 推送个人被膜拜数据
-spec push_peak_worship(#role{}) -> ok.
push_peak_worship(#role{id = RoleId}) ->
    Worship = var:get_role_var(RoleId, other, ?var_role_var_peak_champion_worship, 0),
    sys_conn:pack_send(10320, {Worship}),
    ok.

%% @doc 膜拜状态(0:可膜拜 1:不能膜拜
-spec worship_status(#role{}, role_id()) -> 0..1.
%% worship_status(_Role, {_, <<>>}) -> 1;
worship_status(Role, TarRoleId) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship, {0, []}),
    case lists:member(TarRoleId, RL) of 
        false when Num < 10 -> 0;
        _ -> 1
    end.

%% @doc 膜拜状态(0:可膜拜 1:不能膜拜
-spec worship_status(#role{}, role_id(), pos_integer()) -> 0..1.
worship_status(Role, TarRoleId, ?role_worship_type_guild_dun) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship_guild_dun, {0, []}),
    case lists:member(TarRoleId, RL) of
        false when Num < 10 -> 0;
        _ -> 1
    end;
worship_status(#role{m_arena_cluster = #m_arena_cluster{worship = Num, worship_list = RL}}, TarRoleId, ?role_worship_type_arena_cluster) ->
    case lists:member(TarRoleId, RL) of
        false when Num < 3 -> 0;
        _ -> 1
    end;
worship_status(#role{m_sky_ladder = #m_sky_ladder{worship = Num, worship_list = RL}}, TarRoleId, ?role_worship_type_sky_ladder) ->
    case lists:member(TarRoleId, RL) of
        false when Num < 3 -> 0;
        _ -> 1
    end;
worship_status(Role, TarRoleId, ?role_worship_type_cluster_champion) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship_cluster_champion, {0, []}),
    Max = arena_cluster_champion_data:get_const(like_max),
    case lists:member(TarRoleId, RL) of
        false when Num < Max -> 0;
        _ -> 1
    end;
worship_status(Role, TarRoleId, ?role_worship_type_peak_champion) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship_peak_champion, {0, []}),
    Max = arena_peak_champion_data:get_constant(like_max),
    case lists:member(TarRoleId, RL) of
        false when Num < Max -> 0;
        _ -> 1
    end;
worship_status(#role{m_home = #m_home{worship = Num, worship_list = RL}}, TarRoleId, ?role_worship_type_home) ->
    Limit = home_data:get_const(day_praise_limit),
    case lists:member(TarRoleId, RL) of
        false when Num < Limit -> 0;
        _ -> 1
    end;
worship_status(Role, TarRoleId, ?role_worship_type_cluster_monopoly_dungeons) ->
    {Num, RL} = var:get_var(Role, day, ?var_day_worship_monopoly_dungeons, {0, []}),
    Max = monopoly_dungeons_data:get_const(day_worship_max),
    case lists:member(TarRoleId, RL) of
        false when Num < Max -> 0;
        _ -> 1
    end.

%% @doc 膜拜处理
-spec worship(#role{}, non_neg_integer(), role_id()) -> {ok, #role{}} | {false, binary()}.
worship(Role = #role{id = RoleId, name = RoleName, m_sky_ladder = MSkyLadder = #m_sky_ladder{worship = Num, worship_list = RL}}, ?role_worship_type_sky_ladder, TarRoleId = {_, SrvId}) ->
    Max = 3,    %% 天梯赛可以点赞自己
    case lists:member(TarRoleId, RL) of
        true ->
            {false, ?T("已经膜拜过该玩家了")};
        _ when Num >= Max ->
            {false, util:fbin(?T("每日只可为勇士们点赞~w次，请明天再来！"), [Max])};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    GL = format:val_to_gain(sky_ladder_data:get_const(worship_reward), worship),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("天梯点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text(GL, NRole),
                            notice:alert(NRole, color:msg(?T("膜拜成功，~ts"), [Msg1])),
                            cluster_lib:cast(SrvId, var, acc_role_var, [TarRoleId, other, ?var_role_var_worship_sky_ladder, 0]),
                            Role1 = NRole#role{m_sky_ladder = MSkyLadder#m_sky_ladder{worship = Num + 1, worship_list = [TarRoleId | RL]}},
                            case RoleId =/= TarRoleId of
                                true ->
                                    notice:alert(TarRoleId, util:fbin(?T("~ts在跨服天梯中膜拜了您！"), [color:format({name, RoleId, RoleName})]));
                                _ ->
                                    skip
                            end,
                            {ok, Role1};
                        _ ->
                            {false, ?T("膜拜失败")}
                    end
            end
    end;
worship(Role = #role{id = RoleId, name = RoleName, m_arena_cluster = MArenaCluster = #m_arena_cluster{worship = Num, worship_list = RL}}, ?role_worship_type_arena_cluster, TarRoleId = {_, SrvId}) ->
    Max = 3,    %% 跨服竞技场可以点赞自己
    case lists:member(TarRoleId, RL) of
        true ->
            {false, ?T("已经膜拜过该玩家了")};
        _ when Num >= Max ->
            {false, util:fbin(?T("每日只可为勇士们点赞~w次，请明天再来！"), [Max])};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    GL = format:val_to_gain([arena_cluster_data:get_const(like_reward)], worship),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("跨服竞技场点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text(GL, NRole),
                            notice:alert(NRole, color:msg(?T("膜拜成功，~ts"), [Msg1])),
                            cluster_lib:cast(SrvId, var, acc_role_var, [TarRoleId, other, ?var_role_var_worship_arena_cluster, 0]),
                            Role1 = NRole#role{m_arena_cluster = MArenaCluster#m_arena_cluster{worship = Num + 1, worship_list = [TarRoleId | RL]}},
    
                            case RoleId =/= TarRoleId of
                                true ->
                                    notice:alert(TarRoleId, util:fbin(?T("~ts在跨服竞技场中膜拜了您！"), [color:format({name, RoleId, RoleName})]));
                                _ ->
                                    skip
                            end,
                            arena_cluster:push_red_point(Role1),
                            {ok, Role1};
                        _ ->
                            {false, ?T("膜拜失败")}
                    end
            end
    end;
worship(Role = #role{}, ?role_worship_type_cluster_monopoly_dungeons, TarRoleId) ->    %% 圣夜奇境boss排行榜可以点赞自己
    {Num, RL} = var:get_var(Role, day, ?var_day_worship_monopoly_dungeons, {0, []}),
    Max = arena_cluster_champion_data:get_const(like_max),
    case lists:member(TarRoleId, RL) of
        true ->
            {false, ?T("已经点赞过该玩家了")};
        _ when Num >= Max ->
            {false, ?T("今天点赞次数已达上限")};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    GL = format:val_to_gain(monopoly_dungeons_data:get_const(worship_reward), worship),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            cluster_lib:cast(element(2,TarRoleId), var, acc_role_var, [TarRoleId, other, ?var_role_var_worship_monopoly_dungeons, 0]),
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("圣夜奇境boss排行榜点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text(GL, NRole),
                            notice:alert(NRole, color:msg(?T("点赞成功，~ts"), [Msg1])),
                            Role1 = var:set_var(NRole, day, ?var_day_worship_monopoly_dungeons, {Num + 1, [TarRoleId | RL]}),
                            {ok, Role1};
                        _ ->
                            {false, ?T("点赞失败")}
                    end
            end
    end;
worship(#role{id = RoleId}, _Type, RoleId) ->
    {false, ?T("不能膜拜自己")};
worship(Role = #role{id = RoleId, name = RoleName}, ?role_worship_type_zs_war, TarRoleId) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship_zs_war, {0, []}),
    Max = zs_war_data:get_const(like_times),
    case lists:member(TarRoleId, RL) of 
        true ->
            {false, ?T("已经膜拜过该玩家了")};
        _ when Num >= Max ->
            {false, ?T("今天膜拜次数已达上限")};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    GL = format:val_to_gain(zs_war_data:get_const(like_reward), worship),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("众神战场点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text(GL, NRole),
                            notice:alert(NRole, color:msg(?T("膜拜成功，~ts"), [Msg1])),
                            cluster_lib:cast(element(2,TarRoleId), var, acc_role_var, [TarRoleId, other, ?var_role_var_worship, 0]),
                            Role1 = var:set_var(NRole, five, ?var_day_five_worship_zs_war, {Num + 1, [TarRoleId | RL]}),
                            role_lib:cast(by_id, TarRoleId, {fun(R) ->
                                push_worship(R),
                                case var:get_var(R, five, ?var_day_five_worshiped_zs_war) >= 10 of
                                    true ->
                                        notice:alert(R, util:fbin(?T("~ts为你在众神战场榜上的成绩点赞了！"), [color:format({name, RoleId, RoleName})])),
                                        ok;
                                    _ ->
                                        GL2 = format:val_to_gain(zs_war_data:get_const(liked_reward), worship),
                                        case role_gain:do(R, GL2) of
                                            {ok, NR} ->
                                                log:log_gain(GL, R, NR, ?LS("点赞"), util:fbin("众神战场被点赞 ~w", [RoleId])),
                                                Msg2 = format:gain_text(GL2, NR),
                                                notice:alert(NR, color:msg(?T("玩家~ts为你点赞，~ts"), [{name,RoleId,RoleName},Msg2])),
                                                R1 = var:acc_var(NR, five, ?var_day_five_worshiped_zs_war),
                                                {ok, R1};
                                            _ ->
                                                {ok, R}
                                        end
                                end
                                                             end}),
                            {ok, Role1};
                        _ ->
                            {false, ?T("膜拜失败")}
                    end
            end
    end;
worship(Role = #role{id = RoleId, name = RoleName, m_home = MHome = #m_home{worship = Num, worship_list = RL}}, ?role_worship_type_home, TarRoleId = {_, SrvId}) ->
    Max = home_data:get_const(day_praise_limit),
    case lists:member(TarRoleId, RL) of
        true ->
            {false, ?T("今天已点赞过该家园了")};
        _ when Num >= Max ->
            {false, util:fbin(?T("每日只可点赞~w次，请明天再来！"), [Max])};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    IsFriend = friend_lib:is_friend(Role, TarRoleId),
                    Gain = util:if_true(IsFriend, home_data:get_const(friends_praise_reward), home_data:get_const(normal_praise_reward)),
                    GL = format:val_to_gain(Gain, worship),
                    case role_gain:do(Role, GL) of
                        {ok, Role2} ->
                            TarWorship = var:get_role_var_cluster(TarRoleId, other, ?var_role_var_worship_home, 0),
                            cluster_lib:cast(SrvId, var, acc_role_var, [TarRoleId, other, ?var_role_var_worship_home, 0]),
                            cluster_lib:cast(SrvId, home_mgr, info, [{update_rank, TarRoleId, worship}]),
                            NRole = role_trigger:fire(#evt_worship{type = ?role_worship_type_home}, Role2),
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("家园点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text(GL, NRole),
                            notice:alert(NRole, color:msg(?T("点赞成功，~ts"), [Msg1])),
                            notice:alert(TarRoleId, util:fbin(?T("~ts点赞了您的家园"), [color:format({name, RoleId, RoleName})])),
                            Role1 = NRole#role{m_home = MHome#m_home{worship = Num + 1, worship_list = [TarRoleId | RL]}},
                            home:push_change_data(Role1),
                            role:pack_send(TarRoleId, 26012, {TarWorship + 1}),
                            {ok, Role1};
                        _ ->
                            {false, ?T("点赞失败")}
                    end
            end
    end;
worship(Role = #role{}, ?role_worship_type_guild_dun, TarRoleId) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship_guild_dun, {0, []}),
    Max = guild_dun_data:const(praise_time),
    case lists:member(TarRoleId, RL) of
        true ->
            {false, ?T("已经点赞过该玩家了")};
        _ when Num >= Max ->
            {false, util:fbin(?T("每日只可为勇士们点赞~w次，请明天再来！"), [Max])};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    GL = format:val_to_gain(guild_dun_data:const(praise_reward), worship),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("联盟副本点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text(GL, NRole),
                            notice:alert(NRole, color:msg(?T("点赞成功，~ts"), [Msg1])),
                            cluster_lib:cast(element(2,TarRoleId), var, acc_role_var, [TarRoleId, other, ?var_role_var_worship_guild_dun, 0]),
                            Role1 = var:set_var(NRole, five, ?var_day_five_worship_guild_dun, {Num + 1, [TarRoleId | RL]}),
                            {ok, Role1};
                        _ ->
                            {false, ?T("点赞失败")}
                    end
            end
    end;
worship(Role = #role{}, ?role_worship_type_cluster_champion, TarRoleId) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship_cluster_champion, {0, []}),
    Max = arena_cluster_champion_data:get_const(like_max),
    case lists:member(TarRoleId, RL) of
        true ->
            {false, ?T("已经膜拜过该玩家了")};
        _ when Num >= Max ->
            {false, ?T("今天膜拜次数已达上限")};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    GL = format:val_to_gain(arena_cluster_champion_data:get_const(like_reward), worship),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            cluster_lib:cast(element(2,TarRoleId), var, acc_role_var, [TarRoleId, other, ?var_role_var_cluster_champion_worship, 0]),
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("周冠军赛点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text(GL, NRole),
                            notice:alert(NRole, color:msg(?T("膜拜成功，~ts"), [Msg1])),
                            Role1 = var:set_var(NRole, five, ?var_day_five_worship_cluster_champion, {Num + 1, [TarRoleId | RL]}),
                            NRole2 = role_trigger:fire(#evt_worship{type = ?role_worship_type_cluster_champion}, Role1),
                            {ok, NRole2};
                        _ ->
                            {false, ?T("膜拜失败")}
                    end
            end
    end;
worship(Role = #role{}, ?role_worship_type_peak_champion, TarRoleId) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship_peak_champion, {0, []}),
    Max = arena_peak_champion_data:get_constant(like_max),
    case lists:member(TarRoleId, RL) of
        true ->
            {false, ?T("已经膜拜过该玩家了")};
        _ when Num >= Max ->
            {false, ?T("今天膜拜次数已达上限")};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    GL = format:val_to_gain(arena_peak_champion_data:get_constant(like_reward), worship),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            cluster_lib:cast(element(2,TarRoleId), var, acc_role_var, [TarRoleId, other, ?var_role_var_peak_champion_worship, 0]),
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("周冠军赛点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text(GL, NRole),
                            notice:alert(NRole, color:msg(?T("膜拜成功，~ts"), [Msg1])),
                            Role1 = var:set_var(NRole, five, ?var_day_five_worship_peak_champion, {Num + 1, [TarRoleId | RL]}),
                            NRole2 = role_trigger:fire(#evt_worship{type = ?role_worship_type_peak_champion}, Role1),
                            {ok, NRole2};
                        _ ->
                            {false, ?T("膜拜失败")}
                    end
            end
    end;
worship(Role = #role{id = RoleId, name = RoleName}, _Type, TarRoleId) ->
    {Num, RL} = var:get_var(Role, five, ?var_day_five_worship, {0, []}),
    case lists:member(TarRoleId, RL) of 
        true ->
            {false, ?T("已经膜拜过该玩家了")};
        _ when Num >= 10 ->
            {false, ?T("今天膜拜次数已达上限")};
        _ ->
            case check_worship_target_(TarRoleId) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    GL = [#gain{label = coin, val = 3000}],
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?LS("点赞"), util:fbin("竞技场点赞 ~w", [TarRoleId])),
                            Msg1 = format:gain_text([#gain{label = coin, val = 3000}], NRole),
                            notice:alert(NRole, color:msg(?T("膜拜成功，~ts"), [Msg1])),
                            notice:alert(TarRoleId, util:fbin(?T("~ts为你在竞技场榜上的成绩点赞了！"), [color:format({name, RoleId, RoleName})])),
                            cluster_lib:cast(element(2,TarRoleId), room_feat_mgr, info, [{arena_worship_do_feat, TarRoleId, RoleName, Num + 1}]),
                            role_lib:cast(by_id, TarRoleId, {?MODULE, push_worship, []}),
                            cluster_lib:cast(element(2,TarRoleId), var, acc_role_var, [TarRoleId, other, ?var_role_var_worship, 0]),
                            Role1 = var:set_var(NRole, five, ?var_day_five_worship, {Num + 1, [TarRoleId | RL]}),
                            {ok, Role1};
                        _ ->
                            {false, ?T("膜拜失败")}
                    end
            end
    end.
check_worship_target_(_) -> true.
%% check_worship_target_({_, <<>>}) ->
%%     true;
%% check_worship_target_({Rid, SrvId}) ->
%%     case role_query:local_cache(by_id, {Rid, SrvId}) of 
%%         %% {ok, #role_online{lev = Lev}} when Lev < 20 ->
%%         %%     {false, ?T("目标还只是个新手，还是别膜拜了")};
%%         {ok, _} ->
%%             true;
%%         _ ->
%%             case db:get_row("select lev from role where rid = ? and srv_id = ?", [Rid, SrvId]) of 
%%                 %% {ok, [Lev]} when Lev < 20 ->
%%                 %%     {false, ?T("目标还只是个新手，还是别膜拜了")};
%%                 {ok, _} ->
%%                     true;
%%                 _ ->
%%                     {false, ?T("不存在的角色")}
%%             end
%%     end.

%% @doc 战力计算
-spec calc_power(#role{}) -> {ok, #role{}}.
calc_power(Role = #role{pid = RolePid, lev = RoleLev, type = Type, power = OldPower, max_power = MaxPower, max_power_time = MaxPowerTime, arena_max_power = ArenaMaxPower, arena_max_power_time = ArenaMaxPowerTime,
    arena_elite_power = ArenaEliteMaxPower, arena_elite_max_star = OldArenaEliteStar, arena_elite_power_time = ArenaEliteMaxPowerTime}) ->
    Now = date:unixtime(),
    ArenaPower = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_ARENA),
    Role1 = case ArenaPower >= ArenaMaxPower of
        true -> Role#role{arena_power = ArenaPower, arena_max_power = ArenaPower, arena_max_power_time = Now};
        _ -> Role#role{arena_power = ArenaPower}
    end,
    ArenaElitePower = arena_elite_lib:get_sys_formation_power(Role1),
    ArenaEliteStar = arena_elite_lib:get_sys_formation_star(Role1),
    Role2T = case MaxPower > (ArenaEliteMaxPower + 2000000) of
                 true ->
                     ?INFO("[~ts] ~w修复战力刷新漏洞，角色最大战力为~w, 阵容战力为~w", [Role#role.name, Role#role.id, MaxPower, {ArenaElitePower, ArenaEliteMaxPower}]),
                     Role1#role{arena_elite_power = MaxPower, arena_elite_power_time = Now};
                 _ when ArenaElitePower >= ArenaEliteMaxPower ->
                     Role1#role{arena_elite_power = ArenaElitePower, arena_elite_power_time = Now};
                 _ -> Role1
            end,

    #formation_lineup{pos_info = PosInfo} = formation_lib:query_formation_info(Role),
    PIds = [PId || #formation_pos{id = PId} <- PosInfo],
    Power = partner_lib:get_power(Role, PIds),
    PowerStar = partner_lib:get_partner_star(Role, PIds),

    Role2 = case ArenaEliteStar > OldArenaEliteStar orelse ArenaEliteStar > 55 of
                true -> Role2T#role{arena_elite_max_star = ArenaEliteStar};
                _ when MaxPower > 2000000 andalso OldArenaEliteStar < 50 ->
                    ?INFO("[~ts] ~w修复战力刷新漏洞，角色最大战力为~w, 阵容星数为~w", [Role#role.name, Role#role.id, MaxPower, {OldArenaEliteStar, ArenaEliteStar}]),
                    Role2T#role{arena_elite_max_star = PowerStar};
                _ ->
                    Role2T
            end,
    NewRole = #role{max_power = NewMaxPower} = case Power >= MaxPower of
        true ->
            Role2Temp =  Role2#role{power = Power, max_power = Power, max_power_time = Now},
            BestStr = partner_lib:get_partner_formations(PIds, Role2Temp, <<>>),
            put(role_power_log_sub, true),
            var:set_var(Role2Temp, other, ?var_other_best_power_formations, BestStr);
        _ -> Role2#role{power = Power}
    end,
    arena_team_member:update_member(NewRole, check_power),
    case Power =/= OldPower andalso is_pid(RolePid) of
        true -> 
            role:pack_send(Role, 10306, {Power, NewMaxPower}),
            power_gift:fire(NewRole, MaxPower),
            rank_listener:handle(power, NewRole, 1),
            role_trigger:async_fire(RolePid, [#evt_power{}, #r_evt_power{power = NewMaxPower, cache = #{power_number => NewMaxPower}}]);
        _ -> pass
    end,
    NewRole2 =
    case Type == robot of
        true -> NewRole;
        _ ->
            role_robot:sync_role(NewRole),
            case var:get_var(NewRole, other, ?var_other_role_log_power, ?false) of
                ?false when RoleLev >= 15 ->
                    log:save(role_power_info, {NewRole}),
                    var:set_var(NewRole, other, ?var_other_role_log_power, ?true);
                _ ->
                    NewRole
            end
    end,
    {ok, NewRole2}.

%% @doc 角色cd计时
-spec check_cd(CmdName :: atom()) -> true | false.
check_cd(CmdName) ->
    Time = get_cd(CmdName),
    check_cd(CmdName, Time).
check_cd(CmdName, Time) ->
    Now = date:unixtime(ms),
    case get(CmdName) of
        T when is_integer(T) ->
            case Now - T >= Time of
                true ->
                    put(CmdName, Now),
                    true;
                false -> false
            end;
        _ ->
            put(CmdName, Now),
            true
    end.

%% @doc 角色cd计时
-spec check_cd_with_end_time(CmdName :: atom()) -> true | {false, integer()}.
check_cd_with_end_time(CmdName) ->
    Time = get_cd(CmdName),
    check_cd_with_end_time(CmdName, Time).
check_cd_with_end_time(CmdName, Time) ->
    Now = date:unixtime(ms),
    case get(CmdName) of
        T when is_integer(T) ->
            case Now - T >= Time of
                true ->
                    put(CmdName, Now),
                    true;
                false -> {false, max(0, (Time+T - Now) div 1000)}
            end;
        _ ->
            put(CmdName, Now),
            true
    end.

%% @doc 相应的cd时间，单位：毫秒
get_cd(_) -> 1000.

%% @doc 获取省市信息
get_city_name(#role{m_room = #m_room{city_id = CityId}}) ->
    case role_career_data:get_city_info(CityId) of
        {ProvinceName, CityName} -> {ProvinceName, CityName};
        _ -> {util:get(province_name, <<>>), util:get(city_name, <<>>)}
    end.

%% 限制多条件开放
-spec check_open_cond(list(), #role{}) -> true | {false, bitstring()}.
check_open_cond([], _Role) -> true;
check_open_cond([{open_day, OpenDay}|Rest], Role) ->
    case game_lib:server_open_time(day) >= OpenDay of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("开服天数不足")}
    end;
check_open_cond([{reg_day, OpenDay}|Rest], Role) ->
    EndTime = holiday_role:parse_time({reg_day, OpenDay}, Role),
    case date:unixtime() >= EndTime of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("注册天数不足")}
    end;
check_open_cond([{reg_day_less, Day}|Rest], Role = #role{reg_time = RegTime}) ->
    EndTime = RegTime + ?day_s(Day),
    case date:unixtime() < EndTime of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("注册天数不满足条件")}
    end;
check_open_cond([{open_day_time, OpenDay, Time}|Rest], Role) ->    %% 到某个时间的开服天数
    TimeStamp = date:parse_time(Time),
    OpenTime = game_lib:server_open_time(ms),
    StampOpenDay = max(1, (date:unixtime({zero, TimeStamp}) - date:unixtime({zero, OpenTime})) div ?day_s + 1),
    case StampOpenDay >= OpenDay of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("开服天数不足")}
    end;
check_open_cond([{open_srv_time, min, Time}|Rest], Role) ->    %% 最小开服时间
    TimeStamp = date:parse_time(Time),
    OpenTime = game_lib:server_open_time(ms),
    case OpenTime >= TimeStamp of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("开服天数不足")}
    end;
check_open_cond([{open_srv_time, max, Time}|Rest], Role) ->    %% 最小开服时间
    TimeStamp = date:parse_time(Time),
    OpenTime = game_lib:server_open_time(ms),
    case OpenTime =< TimeStamp of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("开服天数不足")}
    end;
check_open_cond([{dun, DunId}|Rest], Role) ->
    case dungeon:is_pass(Role, DunId) of
        true ->
            check_open_cond(Rest, Role);
        false ->
            case dungeon_data:get(DunId) of
                #dungeon_data{name = Name} ->
                    Msg = util:fbin(?T("需通关~ts解锁"), [Name]),
                    {false, Msg};
                _ ->
                    {false, ?T("未通关相应副本")}
            end
    end;
check_open_cond([{lev, LimitLev}|Rest], Role = #role{lev =Lev}) ->
    case LimitLev =< Lev of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未达到相应等级")}
    end;
check_open_cond([{lev_max, LimitLev}|Rest], Role = #role{lev =Lev}) ->
    case Lev =< LimitLev of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未达到相应等级")}
    end;
check_open_cond([{lev_equal, LimitLev}|Rest], Role = #role{lev =Lev}) ->
    case LimitLev =:= Lev of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未达到相应等级")}
    end;
check_open_cond([{charge_sum, Val1, Val2}|Rest], Role) ->
    AllCharge = charge_misc:charge_sum(Role),
    case AllCharge >= Val1 andalso AllCharge =< Val2 of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未在相应充值金额区间内")}
    end;
check_open_cond([{world_lev, LimitLev}|Rest], Role) ->
    WorldLev = world_lev:get_world_lev(),
    case LimitLev =< WorldLev of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未达到相应的世界等级")}
    end;
check_open_cond([{dungeon_heaven, DunId}|Rest], Role) ->
    case DunId == 0 orelse dungeon_heaven_lib:check_dun_finish(Role, DunId) of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未通关指定天界副本")}
    end;
check_open_cond([{prevlogout, PrevLogoutTimeLimit}|Rest], Role) ->
    PrevLogoutTime = role_lib:get_logout_time(Role),
    Now = date:unixtime(),
    DayDiff = date:day_diff(PrevLogoutTime, Now) + 1,
    case PrevLogoutTime =/= 0 andalso PrevLogoutTimeLimit >= DayDiff of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未满足离线时长")}
    end;
check_open_cond([{prevlogout_day, PrevLogoutTimeLimit}|Rest], Role) ->
    PrevLogoutTime = role_lib:get_logout_time(Role),
    Now = date:unixtime(),
    DayDiff = date:day_diff(PrevLogoutTime, Now) + 1,
    case PrevLogoutTime =/= 0 andalso PrevLogoutTimeLimit < DayDiff of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未满足离线时长")}
    end;
check_open_cond([{finish_room_feat, RoomFeatId}|Rest], Role = #role{m_room_feat = #m_room_feat{finish = Finish}}) ->
    case lists:keymember(RoomFeatId, 1, Finish) of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未满足前置条件")}
    end;
check_open_cond([{soft, SoftLimit}|Rest], Role = #role{m_home = #m_home{max_sum_soft = MaxSumSoft}}) ->
    case SoftLimit =< MaxSumSoft of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未满足舒适度")}
    end;
check_open_cond([{max_tower_equal, Tower}|Rest], Role = #role{}) ->
    case star_tower:tower(Role) =:= Tower of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未满足通关试练塔层数")}
    end;
check_open_cond([{have_enter_dungeon, 1}|Rest], Role = #role{id = RoleId}) ->
    case var:get_role_var_cluster(RoleId, other, ?var_role_dungeon_heaven_flag, ?false) of
        ?false ->
            check_open_cond(Rest, Role);
        _ ->
            {false, ?T("未进入过天界副本")}
    end;
check_open_cond([{channel, ChannelList}|Rest], Role = #role{reg_channel = Channel}) ->
    case lists:member(Channel, ChannelList) of
        true ->
            check_open_cond(Rest, Role);
        _ ->
            {false, ?T("未满足渠道限制")}
    end;
check_open_cond([{hero_star, NeedStar, Num} | Rest], Role = #role{partner_bag = #partner_bag{partner_had = HasList}}) ->
    case length([{Id, Star}|| {Id, _, _, Star} <- HasList, Star >= NeedStar]) >= Num of
        true ->
            check_open_cond(Rest, Role);
        _ ->
            {false, ?T("未满足渠道限制")}
    end;
check_open_cond([{holy_eqm_score, Score} | Rest], Role = #role{m_recruit = #m_recruit{all_score = AllScore}}) ->
    case AllScore >= Score of
        true ->
            check_open_cond(Rest, Role);
        _ ->
            {false, ?T("未满足神装总评分限制")}
    end;
check_open_cond([{holy_eqm_score_max, Score} | Rest], Role = #role{m_recruit = #m_recruit{all_score = AllScore}}) ->
    case AllScore =< Score of
        true ->
            check_open_cond(Rest, Role);
        _ ->
            {false, ?T("未满足神装总评分限制")}
    end;
check_open_cond([{guild_break_skill, Career} | Rest], Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}) ->
    case lists:keyfind(Career, #guild_skill_break_group.career, BreakGroups) of
        #guild_skill_break_group{} ->
            check_open_cond(Rest, Role);
        _ ->
            {false, ?T("没有突破该公会技能")}
    end;
check_open_cond(Cond, Role) ->
    ?ERR("[~ts]开启条件配置出错[~w]", [Role#role.name, Cond]),
    {false, ?T("开启条件不足")}.
