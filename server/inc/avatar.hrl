%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 头像框
%%% @end
%%% Created : 13 Sep 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

-define(avatar_ver, 1).                  % 角色头像框数据版本号
-define(avatar_frame_ver, 1).            % 头像框数据版本号

%% 头像框数据
-record(m_avatar, {
            %% 版本号
            ver = ?avatar_ver
            %% 当前头像框
            , used = 0
            %% 头像框列表[#avatar_frame{}]
            , frames = []
           }
       ).

%% 头像框
-record(avatar_frame, {
            %% 版本号
            ver = ?avatar_frame_ver
            %% 基础Id
            , base_id = 0
            %% 过期时间
            , expire_time = 0
           }
       ).

%% 头像框配置数据
-record(avatar_frame_data, {
            %% 基础Id
            base_id = 0
            %% 名称
            , name = <<>>
            %% 组
            , group = 0
            %% 激活消耗
            , loss = []
            %% 是否面板激活
            , is_panel = 0
            %% 时效类型
            , expire_type = 0
            %% 过期时间
            , expire_time = 0
            %% 时效叠加类型
            , overlap = 0
            %% 属性
            , attr = []
           }
       ).
