%%----------------------------------------------------
%% 共鸣石碑
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(resonate_lib).
-export([
    gm_set_lev/2
    ,init/0
    ,login/1
    ,info/1
    ,auto_calc_pos/1
    ,get_attr/1
    ,do_fire_calc/2
    ,set_pos/4
    ,lev_up/1
    ,lev_fire/1
    ,get_ids/1
    ,get_lev/1
    ,check_open/1
]).
-include("common.hrl").
-include("role.hrl").
-include("resonate.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% GM设等级
gm_set_lev(Role= #role{m_resonate = MR}, NewLev) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case resonate_data:get_lev_expend(NewLev) of
                [_|_] ->
                    NewMR = MR#m_resonate{lev = NewLev},
                    NewRole = Role#role{m_resonate = NewMR},
                    NewRole2 = do_calc(NewRole, true),
                    info(NewRole2),
                    {ok, NewRole2};
                _ ->
                    {false, ?T("共鸣石碑等级不存在")}
            end
    end.

%% @doc 初始化
init() -> #m_resonate{}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(RRole1 = #role{m_resonate = #m_resonate{list = RList}}) ->
    %% 先保存原阵容的最高星数
    MaxStar = max(var:get_var(RRole1, other, ?var_other_resonate_max_star, 0), partner_lib:get_partner_star(RRole1, [Id || {_, Id} <- RList])),
    Role1 = var:set_var(RRole1, other, ?var_other_resonate_max_star, MaxStar),
    case cystal_resonate:check_open(Role1) of
        true ->
            Role2 = cystal_resonate:fire_cystal_max_lev(Role1),
            Role3 = cystal_resonate:fire(Role2),
            Role = #role{m_resonate = MR = #m_resonate{list = List}} = cystal_resonate:clear_cell(Role3),
            case check_open(Role) of
                true ->
                    {NList, _} = login_check_pos(Role),
                    NMR = MR#m_resonate{list = NList},
                    NRole = Role#role{m_resonate = NMR},
                    NewRole = do_calc(NRole, false),
                    {ok, NewRole};
                _ ->
                    MaxStar1 = max(var:get_var(Role, other, ?var_other_resonate_max_star, 0), partner_lib:get_partner_star(Role, [Id || {_, Id} <- List])),
                    NewRole = var:set_var(Role, other, ?var_other_resonate_max_star, MaxStar1),
                    {ok, NewRole}
            end;
        _ ->
            MaxStar1 = max(var:get_var(Role1, other, ?var_other_resonate_max_star, 0), partner_lib:get_partner_star(Role1, [Id || {_, Id} <- RList])),
            NewRole1 = var:set_var(Role1, other, ?var_other_resonate_max_star, MaxStar1),
            {ok, NewRole1}
    end.

%% 检查新的阵位解锁
login_check_pos(Role = #role{m_resonate = #m_resonate{list = List}}) ->
    Fun = fun({Pos, Id}, Acc) ->
        case partner_lib:get_partner(Role, Id) of
            #partner{} -> [{Pos, Id} | Acc];
            _ -> [{Pos, 0} | Acc]
        end
    end,
    List2 = lists:foldl(Fun, [], List),
    AllPos = resonate_data:get_all_pos(),
    login_check_pos(Role, AllPos, List2, false).
login_check_pos(_Role, [], List, Flag) -> {List, Flag};
login_check_pos(Role, [Pos | AllPos], List, Flag) ->
    case lists:keymember(Pos, 1, List) of
        true -> login_check_pos(Role, AllPos, List, Flag);
        _ ->
            case check_pos_is_open(Role, Pos) of
                true ->
                    login_check_pos(Role, AllPos, [{Pos, 0} | List], true);
                _ ->
                    login_check_pos(Role, AllPos, List, Flag)
            end
    end.

%% @doc 请求石碑信息
-spec info(#role{}) -> ok.
info(Role = #role{m_resonate = #m_resonate{lev = Lev, list = List, all_attr = Attrs}}) ->
    MaxStar = var:get_var(Role, other, ?var_other_resonate_max_star, 0),
    CliAttrs = [{attr_data:atom_to_int(AttrType), util:uceil(Val*1000)} || {AttrType, Val} <- Attrs],
    sys_conn:pack_send(26400, {Lev, List, CliAttrs, MaxStar}).

%% @doc 请求石碑当前总属性加成
-spec get_attr(#role{}) -> ok.
get_attr(Role = #role{m_resonate = #m_resonate{all_attr = Attrs}}) ->
    Attrs.
%%    case check_open(Role) of
%%        true -> Attrs;
%%        _ -> []
%%    end.

%% @doc 请求石碑当前总属性加成
-spec get_ids(#role{}) -> ok.
get_ids(#role{m_resonate = #m_resonate{list = List}}) ->
    [Id || {_, Id} <- List].

%% @doc 角色等级提升触发
-spec lev_fire(#role{}) -> ok.
lev_fire(Role = #role{m_resonate = MR = #m_resonate{list = List}}) ->
    AllPos = resonate_data:get_all_pos(),
    case login_check_pos(Role, AllPos, List, false) of
        {NList, true} ->
            NMR = MR#m_resonate{list = NList},
            NRole = Role#role{m_resonate = NMR},
            NewRole = do_calc(NRole, false),
            info(NewRole),
            NewRole;
        _ ->
            Role
    end.

%% @doc 升级
-spec get_lev(#role{}) -> ok.
get_lev(#role{m_resonate = #m_resonate{lev = Lev}}) ->
    Lev.

%% @doc 升级
-spec lev_up(#role{}) -> ok.
lev_up(Role = #role{m_resonate = MR = #m_resonate{lev = Lev}}) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            MaxLev = resonate_data:get_max_lev(),
            case resonate_data:get_lev_expend(Lev) of
                Expend0 = [_|_] when Lev < MaxLev ->
                    Expend = lists:reverse(Expend0),  %% 因为要优先弹特殊道具，所以做下倒叙
                    Loss = format:val_to_loss(Expend, resonate_lev_up),
                    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                        {ok, NRole, _} ->
                            log:log_gain(Loss, Role, NRole, ?log_resonate_lev, util:fbin(?T("石碑升级:~w"), [Lev])),
                            NewMR = MR#m_resonate{lev = Lev + 1},
                            NewRole = NRole#role{m_resonate = NewMR},
                            NewRole1 = do_calc(NewRole, true),
                            NewRole2 = role_trigger:fire(#evt_resonate_levup{}, NewRole1),
                            info(NewRole2),
                            {ok, NewRole2};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("共鸣石碑已满级")}
            end
    end.

%% @doc 供奉英雄上阵后重新计算振幅属性和赋能星级
auto_calc_pos(Role = #role{m_resonate = #m_resonate{}}) ->
    case check_open(Role) of
        {false, _} ->
            {ok, Role};
        _ ->
            NewRole = do_calc(Role, true),
            info(NewRole),
            partner_resonate:push_base_info(NewRole),
            {ok, NewRole}
    end.

%% @doc 上阵/下阵（1:上阵 2:下阵）
-spec set_pos(#role{}, Pos::integer(), PartnerId::integer(), Type::1|2) -> {ok, #role{}}.
set_pos(Role = #role{m_resonate = MR = #m_resonate{list = List}}, Pos, PartnerId, 1) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case lists:keyfind(Pos, 1, List) of
                {Pos, PartnerId} -> {ok, Role};
                {_, _} ->
                    case lists:keyfind(PartnerId, 2, List) of
                        false ->
                            NeedStar = resonate_data:get_const(hero_star_condition),
                            case partner_lib:get_partner(Role, PartnerId) of
                                #partner{end_time = EndTime} when EndTime =/= 0 ->
                                    {false, ?T("赋能英雄不能上阵")};
                                #partner{star = Star} when Star >= NeedStar ->
                                    NewList = lists:keyreplace(Pos, 1, List, {Pos, PartnerId}),
                                    NewMR = MR#m_resonate{list = NewList},
                                    NRole = Role#role{m_resonate = NewMR},
                                    NewRole = do_calc(NRole, true),
                                    info(NewRole),
                                    partner_resonate:push_base_info(NewRole),
                                    {ok, NewRole};
                                #partner{} ->
                                    {false, util:fbin(?T("~w星及以上的伙伴才能放入"), [NeedStar])};
                                _ ->
                                    {false, ?T("参数错误")}
                            end;
                        _ ->
                            {false, ?T("伙伴不能重复使用")}
                    end;
                _ ->
                    {false, ?T("该槽位未激活")}
            end
    end;
set_pos(Role = #role{m_resonate = MR = #m_resonate{list = List}}, Pos, _, _) ->
    case check_open of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case lists:keyfind(Pos, 1, List) of
                {Pos, Id} when Id > 0 ->
                    NewList = lists:keyreplace(Pos, 1, List, {Pos, 0}),
                    NewMR = MR#m_resonate{list = NewList},
                    NRole = Role#role{m_resonate = NewMR},
                    NewRole = do_calc(NRole, true),
                    info(NewRole),
                    partner_resonate:push_base_info(NewRole),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end
    end.

%% @doc 功能是否开启
-spec check_open(#role{}) -> {ok, #role{}} | {false, string()}.
check_open(Role) ->
    NeedAllStar = resonate_data:get_const(amp_all_start_limit),
    MaxStar = var:get_var(Role, other, ?var_other_resonate_max_star, 0),
    case MaxStar >= NeedAllStar of
        true ->
            true;
        _ ->
            {false, util:fbin(?T("增幅需供奉英雄历史最高总星数达~w"), [NeedAllStar])}
    end.

%% @doc 阵位中的伙伴星级变化重新计算属性加成
-spec do_fire_calc(#role{}, pos_integer()) -> #role{}.
do_fire_calc(Role = #role{m_resonate = #m_resonate{list = List}}, PartnerId) ->
    case check_open(Role) of
        true ->
            case lists:keymember(PartnerId, 2, List) of
                true -> do_calc(Role, true);
                _ -> Role
            end;
        _ ->
            Role
    end.
do_calc(Role = #role{m_resonate = MR = #m_resonate{lev = Lev, list = List}}, Flag) ->
    BaseAttr = resonate_data:get_lev_attr(Lev),
    MaxStar = var:get_var(Role, other, ?var_other_resonate_max_star, 0),
    AllStar = max(MaxStar, partner_lib:get_partner_star(Role, [Id || {_, Id} <- List])),
    Rio = resonate_data:get_star_rio(AllStar),
    AllAttr = [{Atom, util:round(Val * (1000 + Rio) * 0.001)} || {Atom, Val} <- BaseAttr],
    NRole = Role#role{m_resonate = MR#m_resonate{all_attr = AllAttr}},
    NewRole = case Flag of
        true -> partner_lib:ref_partner_by_type(NRole, [0], []);
        _ -> partner_lib:calc_all_attr_no_push(NRole)
    end,
    NewRole.



%% 检查槽位是否开启
check_pos_is_open(Role, Pos) when is_integer(Pos) ->
    Cond = resonate_data:get_pos_cond(Pos),
    check_pos_is_open(Role, Cond);
check_pos_is_open(Role = #role{lev = Lev}, [{lev, NeedLev} | Cond]) ->
    case Lev >= NeedLev of
        true -> check_pos_is_open(Role, Cond);
        _ -> false
    end;
check_pos_is_open(_Role, []) -> true;
check_pos_is_open(_Role, _) -> false.
