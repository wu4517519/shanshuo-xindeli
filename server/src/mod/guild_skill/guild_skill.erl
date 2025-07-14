%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 公会技能
%%% @end
%%% Created : 19 Jun 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(guild_skill).

%% API
-export([
         init/0
         , info/2
         , activate/2
         , disable/1
         , set_lev/2
         , calc_attr/2
         , outline/1
         , calc_return_loss/2
         , return_guild_skill/2
         , break/2
         , lev_break_attr/3
         , lev_break_skill/2
         , reset_break_type/2
         , push/3
         , push/2
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("gain.hrl").
-include("partner.hrl").
-include("guild_skill.hrl").
-include("attr.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("assets.hrl").

%% 常量宏
%% -define(guild_skill_lev, guild_skill_data:get_const(lev)).
-define(guild_skill_lev, 0).

%%%===================================================================
%%% GM命令
%%%===================================================================
-export([gm_reset/2, gm_set/2, gm_break/1, gm_set_break/2, gm_info_break/2]).

%%gm突破技能
gm_break(Role) ->
    Fun = fun(Type, Role1) ->
        case break(Role1, Type) of
            {ok, NewRole} ->
                NewRole;
            _ ->
                Role1
        end
          end,
    NewRole1 = lists:foldl(Fun, Role, lists:seq(2, 5)),
    NewRole1.

%%gm公会突破技能
gm_set_break(Role = #role{m_guild_skill = GuildSkill = #m_guild_skill{break_groups = BreakGroup}}, {Type, Lev1, Lev2, Lev3, Lev4, SkillLev}) ->
    case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroup) of
        SingGroup = #guild_skill_break_group{attr_formation = AttrFormation} ->
            SortAttrFormation = lists:keysort(1, AttrFormation),
            NewAttrFormation = gm_do_set_break(SortAttrFormation, [Lev1, Lev2, Lev3, Lev4], []),
            NewSkillId =
            case guild_skill_data:get_break_skill_id_lev({Type, SkillLev}) of
                {SkillId, _NeedLev} ->
                    SkillId;
                _ ->
                    0
            end,
            NewSingGroup = SingGroup#guild_skill_break_group{attr_formation = NewAttrFormation, skill_formation = {NewSkillId, SkillLev}},
            NewBreakGroup = lists:keyreplace(Type, #guild_skill_break_group.career, BreakGroup, NewSingGroup),
            NewGuildSkill = GuildSkill#m_guild_skill{break_groups = NewBreakGroup},
            NewRole = Role#role{m_guild_skill = NewGuildSkill},
            gm_info_break(NewRole, Type),
            NewRole;
        _ ->
            Role
    end.

%%gm公会突破技能
gm_do_set_break(Old, [], AttrFormation) ->
    AttrFormation ++ Old;
gm_do_set_break([], _, AttrFormation) ->
    AttrFormation;
gm_do_set_break([{Id, _} | Rest], [Lev | LevRest], AttrFormation) ->
    gm_do_set_break(Rest, LevRest, [{Id, Lev} | AttrFormation]).

%% gm查看突破技能信息
gm_info_break(Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroup}}, Type) ->
    case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroup) of
        #guild_skill_break_group{attr_formation = AttrFormation, skill_formation = SkillFormation} ->
            notice:alert(Role, util:fbin(?T("公会突破技能 属性~w 技能~w"), [AttrFormation, SkillFormation]));
        _ ->
            notice:alert(Role, ?T("没有该类型")),
            ok
    end.

%% @doc 重置公会技能
-spec gm_reset(#role{}, Career :: integer()) -> {ok, #role{}} | {false, binary()}.
gm_reset(Role = #role{m_guild_skill = MGuildSkill = #m_guild_skill{groups = Groups}}, Career) ->
    AllCareers = guild_skill_data:careers(),
    case Career =:= 0 orelse lists:member(Career, AllCareers) of
        true ->
            {NRole, Careers} =
                case Career of
                    0 ->
                        NewMGuildSkill = MGuildSkill#m_guild_skill{groups = []},
                        {Role#role{m_guild_skill = NewMGuildSkill}, AllCareers};
                    _ ->
                        NewGroups = lists:keydelete(Career, #guild_skill_group.career, Groups),
                        NewMGuildSkill = MGuildSkill#m_guild_skill{groups = NewGroups},
                        {Role#role{m_guild_skill = NewMGuildSkill}, [Career]}
                end,
            {ok, OpenRole} = open_init(NRole, Careers),
            Fun = fun(CareerCfg, TmpRole) ->
                          {ok, NTmpRole} = update_partners(TmpRole, CareerCfg),
                          role:redirect(NTmpRole, 23700, {CareerCfg}),
                          NTmpRole
                  end,
            NewRole = lists:foldl(Fun, OpenRole, Careers),
            {ok, NewRole};
        _ ->
            {false, "英雄职业错误"}
    end.

%% @doc 设置公会技能
-spec gm_set(#role{}, Career :: integer()) -> {ok, #role{}} | {false, binary()}.
gm_set(Role = #role{m_guild_skill = MGuildSkill = #m_guild_skill{groups = Groups}}, Career) ->
    AllCareers = guild_skill_data:careers(),
    case lists:member(Career, AllCareers) of
        true ->
            Fun = fun(Seq, Acc) ->
                GroupIdCfg = guild_skill_data:group_id({Career, Seq}),
                case GroupIdCfg > 0 of
                    true -> [GroupIdCfg | Acc];
                    _ -> Acc
                end
                  end,
            GroupIds = lists:foldl(Fun, [], lists:seq(1, 40)),
            SkillIds = guild_skill_data:skill_ids(lists:max(GroupIds)),
            NewGroup = #guild_skill_group{career = Career, skill_ids = SkillIds, group_ids = GroupIds, group_id = lists:max(GroupIds)},
            NewGroups = lists:keystore(Career, #guild_skill_group.career, Groups, NewGroup),
            NewMGuildSkill = MGuildSkill#m_guild_skill{groups = NewGroups},
            NRole = Role#role{m_guild_skill = NewMGuildSkill},
            {ok, NewRole} = update_partners(NRole, Career),
            role:redirect(NewRole, 23700, {Career}),
            {ok, NewRole};
        false ->
            {false, "英雄职业错误"}
    end.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_guild_skill{}.
init() -> #m_guild_skill{}.

%% @doc 公会技能信息
-spec info(#role{}, PartnerCareer :: integer()) -> ok | {ok, #guild_skill_group{}}.
info(#role{guild_bag = #guild_bag{id = ?guild_null_id}}, _Career) ->
    ok;
info(#role{guild_bag = #guild_bag{lev = GuildLev}, m_guild_skill = #m_guild_skill{groups = Groups}}, Career) ->
    case GuildLev >= ?guild_skill_lev of
        true ->
            case lists:keyfind(Career, #guild_skill_group.career, Groups) of
                Group = #guild_skill_group{} ->
                    {ok, Group};
                _ -> ok
            end;
        false ->
            ok
    end.

%% @doc 设置公会等级
-spec set_lev(Old :: #role{}, New :: #role{}) -> {ok, NewRole :: #role{}}.
set_lev(#role{guild_bag = #guild_bag{id = OldGuildId}}, Role = #role{guild_bag = #guild_bag{lev = GuildLev, id = NewGuildId}}) ->
    case NewGuildId =/= ?guild_null_id of
        true ->
            case GuildLev >= ?guild_skill_lev of
                true ->
                    {ok, NRole} = open_init(Role, guild_skill_data:careers()),
                    case OldGuildId =:= ?guild_null_id of
                        true ->
                            update_partners(NRole);
                        false ->
                            {ok, NRole}
                    end;
                _ ->
                    update_partners(Role)
            end;
        false ->
            update_partners(Role)
    end.

%% @doc 公会技能属性失效
-spec disable(#role{}) -> {ok, #role{}}.
disable(Role) ->
    update_partners(Role).

%% @doc 激活公会技能
-spec activate(#role{}, SkillId :: integer()) -> {ok, #role{}, map()} | {false, binary()}.
activate(#role{guild_bag = #guild_bag{id = ?guild_null_id}}, _Id) ->
    {false, ?T("未加入公会")};
activate(Role, Id) ->
    case check_cond(Role, Id) of
        {ok, SkillCfg = #{loss := LossValL}, Group = #guild_skill_group{career = Career, group_id = GroupId}}->
            Loss = format:val_to_loss(LossValL, del_guild_skill),
            case role_gain:do(Role, Loss, #gain_loss_opts{is_auto_buy = {5}, log_name = ?log_guild_skill}) of
                {ok, LossRole, GainOpts} ->
                    {ok, NewRole} = do_activate(LossRole, SkillCfg, Group),
                    LogMsg = util:fbin(?LS("激活公会技能career:~w,group_id:~w,skill_id:~w"), [Career, GroupId, Id]),
                    log:log_gain(GainOpts, Role, NewRole, ?log_guild_skill, LogMsg),
                    {ok, NewRole, #{career => Career}};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                Err ->
                    ?ERR("[~ts]无法消耗资产激活公会技能Id:~w,Err:~w", [Role#role.name, Id, Err]),
                    {false, ?T("扣除资产失败，无法激活")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
do_activate(Role = #role{m_guild_skill = MGuildSkill = #m_guild_skill{groups = Groups}},
            #{id := Id, group_id := GroupId, seq := Seq}, Group = #guild_skill_group{skill_ids = SkillIds, career = Career, group_ids = GroupIds}
    ) ->
    NextGroupId = next_group_id(Career, GroupId),
    case Seq =/= max_skill_seq(GroupId) orelse NextGroupId =:= 0 of
        true ->
            NewSkillIds = [Id | SkillIds],
            NewGroup = Group#guild_skill_group{skill_ids = NewSkillIds},
            NewGroups = lists:keystore(Career, #guild_skill_group.career, Groups, NewGroup),
            NewMGuildSkill = MGuildSkill#m_guild_skill{groups = NewGroups},
            NRole = role_trigger:fire(#evt_guild_skill{}, Role#role{m_guild_skill = NewMGuildSkill}),
            {ok, NewRole} = update_partners(NRole, Career),
            {ok, NewRole};
        false ->
            NewGroup = Group#guild_skill_group{skill_ids = [], group_id = NextGroupId, group_ids = [GroupId | GroupIds]},
            NewGroups = lists:keystore(Career, #guild_skill_group.career, Groups, NewGroup),
            NewMGuildSkill = MGuildSkill#m_guild_skill{groups = NewGroups},
            NRole = role_trigger:fire(#evt_guild_skill{}, Role#role{m_guild_skill = NewMGuildSkill}),
            {ok, NewRole} = update_partners(NRole, Career),
            PushGroupId = case NextGroupId =:= 0 of
                              true -> GroupId; % 应客户端要求，若达上限时，使用原先的分组id推送
                              _ -> NextGroupId
                          end,
            push_group(NewRole, Career, PushGroupId),
            {ok, NewRole}
    end.

%% @doc 计算伙伴属性
-spec calc_attr(#role{}, #partner{}) -> #attr{}.
calc_attr(#role{guild_bag = #guild_bag{id = ?guild_null_id}, name = _Name}, _Partner) ->
    [];
calc_attr(#role{m_guild_skill = #m_guild_skill{groups = Groups}, name = _Name}, #partner{type = Career, name = _PtnName}) ->
    case lists:keyfind(Career, #guild_skill_group.career, Groups) of
        #guild_skill_group{group_ids = GroupIds, skill_ids = SkillIds} ->
            AllSkillIds = all_skill_ids(GroupIds, SkillIds),
            skill_attr(AllSkillIds, []);
        _ ->
            []
    end.

%% @doc 公会技能概要信息
outline(#role{m_guild_skill = #m_guild_skill{groups = Groups}}) ->
    Outline =
        case [Group || Group = #guild_skill_group{group_id = GroupId} <- Groups, GroupId > 0] of
            GroupL = [_ | _] ->
                [{Career, next_skill_id(SkillIds, GroupId)} || #guild_skill_group{career = Career, skill_ids = SkillIds, group_id = GroupId} <- GroupL];
            _ -> []
        end,
    {ok, Outline}.

%% @doc 突破
-spec break(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
break(#role{guild_bag = #guild_bag{id = ?guild_null_id}}, _Type) ->
    {false, ?T("未加入公会")};
break(Role = #role{m_guild_skill = GuildSkill = #m_guild_skill{break_groups = BreakGroups}}, Type) ->
    case check_break([break, skill, data], Role, Type, #{}) of
        {ok, GuildSkillBreakGroup} ->
            NewBreakGroups = [GuildSkillBreakGroup | BreakGroups],
            NewGuildSkill = GuildSkill#m_guild_skill{break_groups = NewBreakGroups},
            NewRole = Role#role{m_guild_skill = NewGuildSkill},
            push(NewRole, 23710, Type),
            NewRole1 = role_trigger:fire(#evt_guild_break_skill{}, NewRole),
            {ok, NewRole1};
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 升级突破后的属性等级
-spec lev_break_attr(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, string()}.
lev_break_attr(#role{guild_bag = #guild_bag{id = ?guild_null_id}}, _Type, _Id) ->
    {false, ?T("未加入公会")};
lev_break_attr(Role = #role{m_guild_skill = GuildSkill = #m_guild_skill{break_groups = BreakGroups}}, Type, Id) ->
    case check_lev_break_attr([lev, loss], Role, #{type => Type, id => Id}) of
        {ok, {Id, OldLev}, AttrFormation, Loss, GuildSkillGroup} ->
            Expend = format:val_to_loss(Loss, guild_break_lev),
            case role_gain:do_notice(Role, Expend, #gain_loss_opts{need_notify_fail_item = true}) of
                {ok, LossRole} ->
                    NewAttrFormation = lists:keyreplace(Id, 1, AttrFormation, {Id, OldLev + 1}),
                    NewGuildSkillGroup = GuildSkillGroup#guild_skill_break_group{attr_formation = NewAttrFormation},
                    NewBreakGroups = lists:keyreplace(Type, #guild_skill_break_group.career, BreakGroups, NewGuildSkillGroup),
                    NewGuildSkill = GuildSkill#m_guild_skill{break_groups = NewBreakGroups},
                    NewRole = LossRole#role{m_guild_skill = NewGuildSkill},
                    log:log_gain(Expend, Role, NewRole, ?LS("公会突破属性技能"), ?LS("公会升级突破属性")),
                    push(NewRole, 23710, Type),
                    NewRole1 = role_trigger:fire(#evt_guild_skill{}, NewRole),
                    role_robot:sync_role(NewRole1),
                    NewRole2 = day_log(NewRole1, Type),
                    {ok, NewRole2};
                _ ->
                    {false, ?T("资产不足")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 升级突破后的技能等级
-spec lev_break_skill(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
lev_break_skill(#role{guild_bag = #guild_bag{id = ?guild_null_id}}, _Type) ->
    {false, ?T("未加入公会")};
lev_break_skill(Role = #role{m_guild_skill = GuildSkill = #m_guild_skill{break_groups = BreakGroups}}, Type) ->
    case check_lev_break_skill([lev, loss], Role, #{type => Type}) of
        {ok, NewSkillId, OldLev, Loss, GuildSkillGroup} ->
            Expend = format:val_to_loss(Loss, guild_break_lev),
            case role_gain:do_notice(Role, Expend, #gain_loss_opts{need_notify_fail_item = true}) of
                {ok, LossRole} ->
                    NewGuildSkillGroup = GuildSkillGroup#guild_skill_break_group{skill_formation = {NewSkillId, OldLev + 1}},
                    NewBreakGroups = lists:keyreplace(Type, #guild_skill_break_group.career, BreakGroups, NewGuildSkillGroup),
                    NewGuildSkill = GuildSkill#m_guild_skill{break_groups = NewBreakGroups},
                    NewRole = LossRole#role{m_guild_skill = NewGuildSkill},
                    log:log_gain(Expend, Role, NewRole, ?LS("公会突破属性技能"), ?LS("公会升级突破技能")),
                    push(NewRole, 23710, Type),
                    NewRole1 = role_trigger:fire(#evt_guild_skill{}, NewRole),
                    role_robot:sync_role(NewRole1),
                    NewRole2 = day_log(NewRole1, Type),
                    {ok, NewRole2};
                _ ->
                    {false, ?T("资产不足")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 重置突破后的技能
-spec reset_break_type(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
reset_break_type(#role{guild_bag = #guild_bag{id = ?guild_null_id}}, _Type) ->
    {false, ?T("未加入公会")};
reset_break_type(Role = #role{m_guild_skill = GuildSkill = #m_guild_skill{break_groups = BreakGroups}}, Type) ->
    case check_reset_break([type, gain, loss, data], Role, #{type => Type}) of
        {ok, Gain, GuildSkillBreakGroup, LossGold} ->
            GainList = format:val_to_gain(Gain, guild_skill_reset),
            LossList = format:val_to_loss([{?assets_gold, LossGold}], guild_skill_reset),
            GL = GainList ++ LossList,
            case role_gain:do_notice(Role, GL) of
                {ok, GainRole} ->
                    NewBreakGroups = lists:keyreplace(Type, #guild_skill_break_group.career, BreakGroups, GuildSkillBreakGroup),
                    NewGuildSkill = GuildSkill#m_guild_skill{break_groups = NewBreakGroups},
                    NewRole = GainRole#role{m_guild_skill = NewGuildSkill},
                    NewRole1 = var:set_var(NewRole, other, ?var_other_is_first_return_guild_break_skill, ?false),
                    log:log_gain(GL, Role, NewRole1, ?LS("公会突破属性技能"), ?LS("联盟突破属性技能重置")),
                    push(NewRole1, 23710, Type),
                    {ok, NewRole1};
                _ ->
                    {false, ?T("重置失败")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%%推送相关协议
push(#role{guild_bag = #guild_bag{id = ?guild_null_id}}, _Code) ->
    ok;
push(Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, Code = 23711) ->
    IsFirst = var:get_var(Role, other, ?var_other_is_first_return_guild_break_skill, ?true),
    CliBreakGroups = to_cli(BreakGroups, lists:seq(2, 5)),
    sys_conn:pack_send(Code, {CliBreakGroups, IsFirst}),
    ok;
push(_, Code) ->
    ?ERR("协议发送错误~w",[Code]),
    ok.

%%推送相关协议
push(#role{guild_bag = #guild_bag{id = ?guild_null_id}}, _Code, _) ->
    ok;
push(Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, Code = 23710, Type) ->
    IsFirst = var:get_var(Role, other, ?var_other_is_first_return_guild_break_skill, ?true),
    case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroups) of
        #guild_skill_break_group{attr_formation = AttrFormation, skill_formation = {SkillId, Lev}} ->
            sys_conn:pack_send(Code, {AttrFormation, {SkillId, Lev}, Type, IsFirst});
        _ ->
            sys_conn:pack_send(Code, {[], {0, 0}, Type, IsFirst})
    end;
push(_, Code, _) ->
    ?ERR("协议发送错误~w",[Code]),
    ok.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 检查激活条件
check_cond(Role = #role{guild_bag = #guild_bag{lev = GuildLev}, m_guild_skill = #m_guild_skill{groups = Groups}}, Id) ->
    case GuildLev >= ?guild_skill_lev of
        true ->
            case guild_skill_data:get(Id) of
                SkillCfg = #{loss := [_ | _], guild_lev := LevCfg, group_id := GroupId} when GuildLev >= LevCfg ->
                    case lists:keyfind(GroupId, #guild_skill_group.group_id, Groups) of
                        Group = #guild_skill_group{skill_ids = SkillIds} ->
                            case lists:member(Id, SkillIds) of
                                false ->
                                    PrevSkillId = prev_skill_id(SkillCfg),
                                    case PrevSkillId =:= 0 orelse lists:member(PrevSkillId, SkillIds) of
                                        true ->
                                            case check_all_lev_cond(Role, SkillCfg) of 
                                                true ->
                                                    {ok, SkillCfg, Group};
                                                {false, Reason} ->
                                                    {false, Reason}
                                            end;
                                        false ->
                                            {false, ?T("请先激活前置技能")}
                                    end;
                                true ->
                                    {false, ?T("已激活技能")}
                            end;
                        false ->
                            {false, ?T("未开放技能组")}
                    end;
                #{loss := []} ->
                    {false, ?T("消耗配置有误")};
                #{} ->
                    {false, ?T("公会等级不足")};
                _ ->
                    {false, ?T("技能不存在")}
            end;
        _ ->
            {false, ?T("公会等级不足，未开放公会技能")}
    end.

%% 判断所有等级条件
check_all_lev_cond(#role{m_guild_skill = #m_guild_skill{groups = Groups}}, #{cond_all_lev := NeedLev}) when is_integer(NeedLev) andalso NeedLev > 0 ->
    case length(Groups) >= 4 of
        true ->
            do_check_all_lev_cond(Groups, NeedLev);
        _ ->
            {false, util:fbin(?T("继续升级需其他职业技能最低达到~w重天"), [NeedLev + 1])}
    end;
check_all_lev_cond(_Role, _) ->
    true.
do_check_all_lev_cond([], _NeedLev) ->
    true;
do_check_all_lev_cond([#guild_skill_group{group_id = GroupId} | T], NeedLev) ->
    case guild_skill_data:get_group(GroupId) of
        #{group_seq := Lev} when Lev > NeedLev ->
            do_check_all_lev_cond(T, NeedLev);
        _ ->
            {false, util:fbin(?T("继续升级需其他职业技能最低达到~w重天"), [NeedLev + 1])}
    end.

%% @doc 初始公会技能
open_init(Role, []) -> {ok, Role};
open_init(Role = #role{m_guild_skill = MGuildSkill = #m_guild_skill{groups = Groups}}, [Career | Rest]) ->
    NRole =
        case lists:keyfind(Career, #guild_skill_group.career, Groups) of
            false ->
                GroupId = guild_skill_data:group_id({Career, min_group_seq(Career)}),
                NewGroups = [#guild_skill_group{career = Career, group_id = GroupId} | Groups],
                NewMGuildSkill = MGuildSkill#m_guild_skill{groups = NewGroups},
                Role#role{m_guild_skill = NewMGuildSkill};
            _ -> Role
        end,
    open_init(NRole, Rest).

%% @doc 所有已激活的技能Id
all_skill_ids([], Acc) -> Acc;
all_skill_ids([GroupId | Rest], Acc) ->
    Ids = guild_skill_data:skill_ids(GroupId),
    all_skill_ids(Rest, Ids ++ Acc).

%% @doc 技能属性
skill_attr([], Acc) -> Acc;
skill_attr([SkillId | Rest], Acc) ->
    NewAcc =
        case guild_skill_data:get(SkillId) of
            #{attr_list := AttrList = [_ | _]} -> AttrList ++ Acc;
            _ -> Acc
        end,
    skill_attr(Rest, NewAcc).

%% @doc 推送
push_group(Role, Career, GroupId) ->
    role:redirect(Role, 23702, {Career, GroupId}),
    ok.

%% @doc 下一分组id，上限为0
next_group_id(Career, #{group_seq := GroupSeq}) ->
    guild_skill_data:group_id({Career, GroupSeq + 1});
next_group_id(Career, GroupId) when is_integer(GroupId) ->
    GroupCfg = guild_skill_data:get_group(GroupId),
    next_group_id(Career, GroupCfg).

%% @doc 最大技能顺序
max_skill_seq(GroupId) ->
    List = guild_skill_data:skill_seq_list(GroupId),
    case List of
        [_ | _] ->
            lists:max(List);
        _ -> 0
    end.

%% @doc 最小技能顺序
min_skill_seq(GroupId) ->
    List = guild_skill_data:skill_seq_list(GroupId),
    case List of
        [_ | _] ->
            lists:min(List);
        _ -> 0
    end.

%% @doc 最小分组顺序
min_group_seq(Career) ->
    List = guild_skill_data:group_seq_list(Career),
    case List of
        [_ | _] ->
            lists:min(List);
        _ -> 0
    end.

%% @doc 前置技能id
prev_skill_id(#{group_id := GroupId, seq := Seq}) ->
    guild_skill_data:skill_id({GroupId, Seq - 1}).

%% @doc 下一技能ID
next_skill_id([], GroupId) -> guild_skill_data:skill_id({GroupId, min_skill_seq(GroupId)});
next_skill_id([MaxSeqSkillId | _], GroupId) ->
    case guild_skill_data:get(MaxSeqSkillId) of
        #{seq := Seq} ->
            guild_skill_data:skill_id({GroupId, Seq + 1});
        _ ->
            0
    end.

%% @doc 更新伙伴
update_partners(Role) ->
    update_partners(Role, 0).                   % 0表示所有职业
update_partners(Role, Career) ->
    NRole = partner_lib:ref_partner_by_type(Role, [Career], []),
    {ok, NRole}.

%% 计算返还的材料{是否首次，消耗砖钻石，返还材料}
-spec calc_return_loss(#role{}, pos_integer()) -> {pos_integer(), pos_integer(), list()}.
calc_return_loss(Role = #role{m_guild_skill = #m_guild_skill{groups = Groups}}, Career) ->
    case lists:keyfind(Career, #guild_skill_group.career, Groups) of
        #guild_skill_group{group_ids = GroupIds, skill_ids = SkillIds} ->
            GroupLoss = lists:flatten([guild_skill_data:group_id_loss(GroupId) || GroupId <- GroupIds]),
            SkillLoss = lists:flatten([guild_skill_data:skill_id_loss(SkillId) || SkillId <- SkillIds]),
            AllLossT = GroupLoss ++ SkillLoss,
            AllLoss = item_lib:merge(AllLossT, []),
            Fun = fun({ItemId, Rate}, Acc) ->
                    case lists:keyfind(ItemId, 1, Acc) of
                        {_, Count} ->
                            lists:keystore(ItemId, 1, Acc, {ItemId, util:round(Count * Rate / 1000)});
                        _ -> Acc
                    end
                end,
            ReturnGain = lists:foldl(Fun, AllLoss, guild_skill_data:get_const(return_resource_ratio)),
            IsFirst = var:get_var(Role, other, ?var_other_is_first_return_guild_skill, 1),
            LossGold = case IsFirst =:= 1 of
                       true -> guild_skill_data:get_const(first_reset_consume);
                       _ ->
                           AllLev = length(GroupIds) * 6 + length(SkillIds),
                           max(guild_skill_data:get_const(reset_consume_var1), guild_skill_data:get_const(reset_consume_var2) * AllLev)
                   end,
            {IsFirst, LossGold, ReturnGain};
        _ ->
            {0, 0, []}
    end.

%% 重置联盟技能
-spec return_guild_skill(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
return_guild_skill(Role = #role{m_guild_skill = MGuildSkill = #m_guild_skill{groups = Groups}}, Career) ->
    case lists:keyfind(Career, #guild_skill_group.career, Groups) of
        #guild_skill_group{skill_ids = OldSkillIds, group_ids = OldGroupIds} ->
            {IsFirst, LossGold, ReturnGain} = calc_return_loss(Role, Career),
            case ReturnGain of
                [_ | _] ->
                    Loss = format:val_to_loss([{?assets_gold, LossGold}], return_guild_skill),
                    Gain = format:val_to_gain(ReturnGain, return_guild_skill),
                    GL = Loss ++ Gain,
                    case role_gain:do_notice(Role, GL, #gain_loss_opts{need_notify_fail_item = true}) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            InitGroupId = guild_skill_data:group_id({Career, min_group_seq(Career)}),
                            NewGuildSkill = #guild_skill_group{career = Career, group_id = InitGroupId},
                            NewGroups = lists:keystore(Career, #guild_skill_group.career, Groups, NewGuildSkill),
                            NewMGuildSkill = MGuildSkill#m_guild_skill{groups = NewGroups},
                            Role2 = Role1#role{m_guild_skill = NewMGuildSkill},
                            NRole = case IsFirst =:= 1 of
                                        true ->
                                            var:set_var(Role2, other, ?var_other_is_first_return_guild_skill, 0);
                                        _ ->
                                            Role2
                                    end,
                            {ok, NewRole} = update_partners(NRole, Career),
                            log:log_gain(GL, Role, NewRole, ?log_guild_skill, util:fbin("重置联盟技能，职业~w，原激活组~w，原激活技能~w", [Career, OldGroupIds, OldSkillIds])),
                            {ok, NewRole}
                    end;
                _ ->
                    {false, ?T("没有可重置的技能")}
            end;
        _ ->
            {false, ?T("未开启该职业的公会技能")}
    end.

%%检查突破条件
check_break([], _Role, _Type, #{guild_skill_break_group := GuildSkillBreakGroup}) ->
    {ok, GuildSkillBreakGroup};
check_break([break | Rest], Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, Type, Arg) ->
    case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroups) of
        #guild_skill_break_group{} ->
            {false, ?T("已经突破过了")};
        _ ->
            check_break(Rest, Role, Type, Arg)
    end;
check_break([skill | Rest], Role = #role{m_guild_skill = #m_guild_skill{groups = Groups}}, Type, Arg) ->
    MaxLev = ?guild_skill_group_max_lev,
    case lists:keyfind(Type, #guild_skill_group.career, Groups) of
        #guild_skill_group{group_ids = GroupIds, skill_ids = SkillIds} when length(GroupIds) >= MaxLev
            orelse (length(GroupIds) >= (MaxLev - 1) andalso length(SkillIds) >= 6)->
            check_break(Rest, Role, Type, Arg);
        _ ->
            {false, ?T("技能还没达到40重天")}
    end;
check_break([data | Rest], Role, Type, Arg) ->
    case [Id || {Id, DataType} <- guild_skill_data:get_break_attr_list(), DataType =:= Type] of
        [] ->
            {false, ?T("没有对应配置内容")};
        Ids ->
            GuildSkillBreakGroup = #guild_skill_break_group{career = Type, attr_formation = [{IdAttr, 0} || IdAttr <- Ids], skill_formation = {0, 0}},
            check_break(Rest, Role, Type, Arg#{guild_skill_break_group => GuildSkillBreakGroup})
    end;
check_break(_Rest, _Role, _Type, _Arg) ->
    {false, ?T("参数错误")}.

%%检查升级突破后的属性等级
check_lev_break_attr([], _Role, #{attr_formation := AttrFormation, id_lev := {Id, OldLev}, loss := Loss, guild_skill_group := GuildSkillGroup}) ->
    {ok, {Id, OldLev}, AttrFormation, Loss, GuildSkillGroup};
check_lev_break_attr([lev | Rest], Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, Arg = #{type := Type, id := Id}) ->
    case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroups) of
        GuildSkillGroup = #guild_skill_break_group{attr_formation = AttrFormation} ->
            case lists:keyfind(Id, 1, AttrFormation) of
                {Id, OldLev} ->
                    case guild_skill_data:get_break_attr_limit_lev({Id, OldLev}) of
                        NeedLev when is_integer(NeedLev) ->
                            case do_check_attr_lev(AttrFormation, NeedLev) of
                                ok ->
                                    check_lev_break_attr(Rest, Role, Arg#{attr_formation => AttrFormation, id_lev => {Id, OldLev}, guild_skill_group => GuildSkillGroup});
                                _ ->
                                    {false, util:fbin(?T("需要其它~ts属性到达~w级"),  [get_career_type(Type), NeedLev])}
                            end;
                        _ ->
                            {false, ?T("已达到最高等级")}
                    end;
                _ ->
                    {false, ?T("找不到对应的技能")}
            end;
        _ ->
            {false, ?T("找不到对应的技能")}
    end;
check_lev_break_attr([loss | Rest], Role, Arg = #{id_lev := {Id, OldLev}}) ->
    case guild_skill_data:get_break_attr_loss({Id, OldLev}) of
        Loss when is_list(Loss) ->
            check_lev_break_attr(Rest, Role, Arg#{loss => Loss});
        _ ->
            {false, ?T("已达到最高等级")}
    end;
check_lev_break_attr(_Rest, _Role, _Arg) ->
    {false, ?T("参数错误")}.

%%检查升级突破后的属性等级
do_check_attr_lev([], _NeedLev) ->
    ok;
do_check_attr_lev([{_Id, Lev} | Rest], NeedLev) when Lev >= NeedLev ->
    do_check_attr_lev(Rest, NeedLev);
do_check_attr_lev(_, _) ->
    false.

%%检查升级突破后的技能等级
check_lev_break_skill([], _Role, #{skill_id := NewSkillId, old_lev := OldLev, loss := Loss, guild_skill_group := GuildSkillGroup}) ->
    {ok, NewSkillId, OldLev, Loss, GuildSkillGroup};
check_lev_break_skill([lev | Rest], Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, Arg = #{type := Type}) ->
    case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroups) of
        GuildSkillGroup = #guild_skill_break_group{skill_formation = {_OldSkillId, OldLev}, attr_formation = AttrFormation} ->
            case guild_skill_data:get_break_skill_id_lev({Type, OldLev + 1}) of
                {NewSkillId, _} ->
                    case guild_skill_data:get_break_skill_id_lev({Type, OldLev}) of
                        {_, NeedLev} ->
                            case do_check_attr_lev(AttrFormation, NeedLev) of
                                ok ->
                                    check_lev_break_skill(Rest, Role, Arg#{skill_id => NewSkillId, old_lev => OldLev, guild_skill_group => GuildSkillGroup});
                                _->
                                    {false, util:fbin(?T("需要其它~ts属性到达~w级"),  [get_career_type(Type), NeedLev])}
                            end;
                        _ ->
                            {false, ?T("已达到最大等级")}
                    end;
                _ ->
                    {false, ?T("已达到最大等级")}
            end;
        _ ->
            {false, ?T("没有对应的技能")}
    end;
check_lev_break_skill([loss | Rest], Role, Arg = #{type := Type, old_lev := OldLev}) ->
    case guild_skill_data:get_break_skill_loss({Type, OldLev}) of
        Loss when is_list(Loss) ->
            check_lev_break_skill(Rest, Role, Arg#{loss => Loss});
        _ ->
            {false, ?T("已达到最大等级")}
    end;
check_lev_break_skill(_, _, _) ->
    {false, ?T("参数错误")}.

%%  检查重置突破后的技能
check_reset_break([], _Role, #{gain := AllList, new_guild_skill_break_group := GuildSkillBreakGroup, loss := Gold}) ->
    {ok, AllList, GuildSkillBreakGroup, Gold};
check_reset_break([type | Rest], Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, Arg = #{type := Type}) ->
    case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroups) of
        GuildSkillBreakGroup = #guild_skill_break_group{attr_formation = AttrFormation, skill_formation = {_SkillId, SkillLev}} ->
            case length([1 || {_Id, Lev} <- AttrFormation, Lev > 0]) > 0 orelse SkillLev > 0 of
                true ->
                    check_reset_break(Rest, Role, Arg#{guild_skill_break_group => GuildSkillBreakGroup});
                _ ->
                    {false, ?T("当前无需重置")}
            end;
        _ ->
            {false, ?T("你没有突破过改类型")}
    end;
check_reset_break([gain | Rest], Role, Arg = #{guild_skill_break_group := #guild_skill_break_group{attr_formation = AttrFormation,
    skill_formation = {_, SkillLev}}, type := Type}) ->
    AttrResetList = get_break_reset_attr(AttrFormation, []),
    SkillResetList = guild_skill_data:get_break_skill_return({Type, SkillLev}),
    AllList = AttrResetList ++ SkillResetList,
    NewAllList = item_lib:merge(AllList, []),
    check_reset_break(Rest, Role, Arg#{gain => NewAllList});
check_reset_break([data | Rest], Role, Arg = #{type := Type}) ->
    case [Id || {Id, DataType} <- guild_skill_data:get_break_attr_list(), DataType =:= Type] of
        [] ->
            {false, ?T("没有对应配置内容")};
        Ids ->
            GuildSkillBreakGroup = #guild_skill_break_group{career = Type, attr_formation = [{IdAttr, 0} || IdAttr <- Ids], skill_formation = {0, 0}},
            check_reset_break(Rest, Role, Arg#{new_guild_skill_break_group => GuildSkillBreakGroup})
    end;
check_reset_break([loss | Rest], Role, Arg = #{guild_skill_break_group := #guild_skill_break_group{attr_formation = AttrFormation}}) ->
    Gold =
        case var:get_var(Role, other, ?var_other_is_first_return_guild_break_skill, ?true) of
            ?true ->
                ?pvp_first_reset_consume;
            _ ->
                AllLev = lists:sum([Lev || {_Id, Lev} <- AttrFormation]),
                Var1 = ?pvp_reset_consume_var1,
                Var2 = ?pvp_reset_consume_var2,
                max(Var1, Var2 * AllLev)
        end,
    check_reset_break(Rest, Role, Arg#{loss => Gold});
check_reset_break(_, _, _) ->
    {false, ?T("参数错误")}.

%%得到重置时属性的返回
get_break_reset_attr([], AttrResetList) ->
    AttrResetList;
get_break_reset_attr([{Id, Lev} | Rest], AttrResetList) ->
    ResetList =  guild_skill_data:get_break_attr_return({Id, Lev}),
    get_break_reset_attr(Rest, ResetList ++ AttrResetList).

%%每日首日升级上报日志
day_log(Role, Type) ->
    TypeList = var:get_var(Role, day, ?var_day_join_log_guild_break_skill, []),
    case lists:member(Type, TypeList) of
        true ->
            Role;
        _ ->
            TypeName = get_career_type(Type),
            log:save(join, {Role, ?LS("公会pvp技能"), util:fbin(?LS("~ts参与升级玩家"), [TypeName])}),
            NewRole = var:set_var(Role, day, ?var_day_join_log_guild_break_skill, [Type | TypeList]),
            NewRole
    end.


%%得到职业类型
get_career_type(2) ->
    ?LS("法师");
get_career_type(3) ->
    ?LS("战士");
get_career_type(4) ->
    ?LS("坦克");
get_career_type(5) ->
    ?LS("辅助");
get_career_type(Type) ->
    util:fbin("~w职业", [Type]).

%%转换成客户端数据
to_cli(BreakGroups, []) ->
    BreakGroups;
to_cli(BreakGroups, [Career | Rest]) ->
    case lists:keyfind(Career, #guild_skill_break_group.career, BreakGroups) of
        #guild_skill_break_group{} ->
            to_cli(BreakGroups, Rest);
        _ ->
            to_cli([#guild_skill_break_group{career = Career} | BreakGroups], Rest)
    end.
