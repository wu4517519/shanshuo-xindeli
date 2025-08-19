%%----------------------------------------------------
%% 英雄随机池
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------

-include("attr.hrl").
-include("package.hrl").
-include("common.hrl").

-define(PARTNER_RAND_VEER, 1).     %% 租借英雄信息版本号

%% 匹配结构数据
-record(partner_rand_match, {
    %% 唯一id标识
    id = 0                            ::pos_integer()
    %%伙伴bid
    ,bid = 1                            ::pos_integer()
    %%拥有者id
    ,role_id = {0, <<>>}                ::pos_integer()
    %%等级
    ,lev = 1                            ::pos_integer()
    %%星级
    ,star = 1                           ::pos_integer()
    %%伙伴战力
    ,power = 1                          ::pos_integer()
}).

%% 伙伴数据
-record(partner_rand, {
    %%版本号
    ver = ?PARTNER_RAND_VEER  ::pos_integer()
    %% 唯一id标识
    ,id = 0                            ::pos_integer()
    %%伙伴bid
    ,bid = 1                            ::pos_integer()
    %%拥有者id
    ,role_id = {0, <<>>}                            ::pos_integer()
    %% 名字
    ,name = <<>>
    %%等级
    ,lev = 1                            ::pos_integer()
    %%星级
    ,star = 1                           ::pos_integer()
    %%突破技能
    ,break_skills = []                  ::list()
    %% 技能
    ,set_skills = []                    ::list()
    %% 技能
    ,skills = []                        ::list()
    %%进阶次数
    ,break_lev = 1                      ::pos_integer()
    %%伙伴战力
    ,power = 1                          ::pos_integer()
    %%使用的皮肤
    ,use_skin = 0                       ::pos_integer()
    %%限时英雄过期时间
    ,end_time = 1                       ::pos_integer()
    %%总属性
    ,all_attr = #attr{}                 :: #attr{}
    %%基础属性
    ,base_attr = #attr{}                 :: #attr{}
    %%伙伴装备
    ,eqms = []                          ::list()
    %%神器
    ,artifacts = []                     ::list()
    %%神装
    ,holy_eqm = []                      ::list()
    %%天赋技能
    ,dower_skill = []                   ::list()
    %%额外参数
    ,ext = []                           ::list()
}).
