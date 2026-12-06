import {registerRoot, Composition} from 'remotion';
import {Borz} from './Borz.jsx';
// edit.json — тексты и тайминги конкретного ролика (в git не попадает).
// Образец: edit.example.json
import edit from './edit.json';

const Root = () => (
  <Composition id="Borz" component={Borz} defaultProps={{edit}}
    durationInFrames={edit.durationInFrames} fps={edit.fps} width={1080} height={1920}/>
);
registerRoot(Root);
